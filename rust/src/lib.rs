use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

use base64::{Engine as _, engine::general_purpose::STANDARD};
use jni::JNIEnv;
use jni::JavaVM;
use jni::objects::{GlobalRef, JByteArray, JClass, JObject, JString, JValue};
use jni::sys::{jbyteArray, jlong, jstring};
use once_cell::sync::Lazy;
use once_cell::sync::OnceCell;
use serde::{Deserialize, Serialize};
use tokio::runtime::Runtime;
use tokio::sync::RwLock;
use vtop_client::VtopClient;
use vtop_client::client::{Hop, HopFuture, HopResponse, Transport, TransportError, VITAP_INTERMEDIATE_CA_PEM};
use vtop_client::session::CookieStore;
use vtop_proto::error::VtopError;
use vtop_proto::inputs::{
    ContactNumber, CourseFilePath, OutingDate, OutingPassId, OutingTime, Password, SemesterId,
    Username,
};
use vtop_proto::outing::{GeneralOutingApplication, OutingKind, WeekendOutingApplication};
use vtop_proto::spec::{self, Query};
use vtop_proto::types::PersistedVtopSession;

static RUNTIME: Lazy<Runtime> =
    Lazy::new(|| Runtime::new().expect("Failed to initialize Tokio runtime"));

static CLIENT: Lazy<RwLock<Option<VtopClient>>> = Lazy::new(|| RwLock::new(None));
static JVM: OnceCell<JavaVM> = OnceCell::new();
static HOST: OnceCell<GlobalRef> = OnceCell::new();

#[derive(Deserialize)]
struct JniHttpEnvelope {
    ok: bool,
    #[serde(default)]
    status: u16,
    #[serde(default)]
    headers: Vec<(String, String)>,
    #[serde(default)]
    url: String,
    #[serde(default)]
    body_b64: String,
    saved_size: Option<u64>,
    error_kind: Option<String>,
    error: Option<String>,
}

#[derive(Debug)]
struct JniTransport;

impl Transport for JniTransport {
    fn send(&self, hop: Hop) -> HopFuture<'_> {
        Box::pin(async move {
            tokio::task::spawn_blocking(move || send_via_jni(hop))
                .await
                .map_err(|e| TransportError::Other(format!("transport join error: {e}")))?
        })
    }
}

fn send_via_jni(hop: Hop) -> Result<HopResponse, TransportError> {
    let vm = JVM
        .get()
        .ok_or_else(|| TransportError::Other("RustTransportBridge not initialized (JVM)".into()))?;
    let host = HOST
        .get()
        .ok_or_else(|| TransportError::Other("RustTransportBridge not initialized (host)".into()))?;
    let mut env = vm
        .attach_current_thread()
        .map_err(|e| TransportError::Other(format!("JNI attach failed: {e}")))?;

    let raw_json: String = env
        .with_local_frame(16, |env| -> jni::errors::Result<String> {
            let headers_json = serde_json::to_string(&hop.headers).unwrap_or_else(|_| "[]".into());
            let j_method = env.new_string(&hop.method)?;
            let j_url = env.new_string(&hop.url)?;
            let j_headers = env.new_string(&headers_json)?;
            let j_body = env.byte_array_from_slice(&hop.body)?;
            let j_download = match &hop.download_to {
                Some(path) => env.new_string(path.to_string_lossy().as_ref())?,
                None => JString::from(JObject::null()),
            };
            let timeout_ms = i64::try_from(hop.timeout.as_millis()).unwrap_or(i64::MAX);
            let connect_ms = i64::try_from(hop.connect_timeout.as_millis()).unwrap_or(i64::MAX);

            let ret = env.call_method(
                host.as_obj(),
                "sendHttp",
                "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;[BJJLjava/lang/String;)Ljava/lang/String;",
                &[
                    JValue::Object(&j_method),
                    JValue::Object(&j_url),
                    JValue::Object(&j_headers),
                    JValue::Object(&j_body),
                    JValue::Long(timeout_ms as jlong),
                    JValue::Long(connect_ms as jlong),
                    JValue::Object(&j_download),
                ],
            )?;

            let j_str = JString::from(ret.l()?);
            if j_str.is_null() {
                return Ok(String::new());
            }
            Ok(env.get_string(&j_str)?.to_string_lossy().into_owned())
        })
        .map_err(|e| {
            let _ = env.exception_clear();
            TransportError::Other(format!("JNI sendHttp failed: {e}"))
        })?;

    if raw_json.is_empty() {
        return Err(TransportError::Other("Empty transport response".into()));
    }

    let parsed: JniHttpEnvelope = serde_json::from_str(&raw_json)
        .map_err(|e| TransportError::Other(format!("Invalid transport JSON: {e}")))?;

    if !parsed.ok {
        let msg = parsed
            .error
            .unwrap_or_else(|| "Unknown Android HTTP error".into());
        return Err(match parsed.error_kind.as_deref() {
            Some("TIMEOUT") => TransportError::Timeout(msg),
            Some("CONNECT") => TransportError::Connect(msg),
            _ => TransportError::Other(msg),
        });
    }

    if let Some(size) = parsed.saved_size {
        Ok(HopResponse::saved(
            parsed.status,
            parsed.headers,
            parsed.url,
            size,
        ))
    } else {
        let body_bytes = if parsed.body_b64.is_empty() {
            Vec::new()
        } else {
            STANDARD
                .decode(parsed.body_b64.as_bytes())
                .map_err(|e| TransportError::Other(format!("Base64 body decode failed: {e}")))?
        };
        Ok(HopResponse::whole(
            parsed.status,
            parsed.headers,
            parsed.url,
            body_bytes,
        ))
    }
}

#[derive(Debug)]
struct JniCookieStore;

impl CookieStore for JniCookieStore {
    fn header_for(&self, url: &str) -> Option<String> {
        let vm = JVM.get()?;
        let host = HOST.get()?;
        let mut env = vm.attach_current_thread().ok()?;
        let out = env.with_local_frame(8, |env| -> jni::errors::Result<Option<String>> {
            let j_url = env.new_string(url)?;
            let ret = env.call_method(
                host.as_obj(),
                "cookieHeaderFor",
                "(Ljava/lang/String;)Ljava/lang/String;",
                &[JValue::Object(&j_url)],
            )?;
            let j_str = JString::from(ret.l()?);
            if j_str.is_null() {
                return Ok(None);
            }
            let s = env.get_string(&j_str)?.to_string_lossy().into_owned();
            Ok((!s.is_empty()).then_some(s))
        });
        match out {
            Ok(v) => v,
            Err(_) => {
                let _ = env.exception_clear();
                None
            }
        }
    }

    fn set_cookies(&self, url: &str, set_cookies: &[&str]) {
        if set_cookies.is_empty() {
            return;
        }
        let Some(vm) = JVM.get() else { return };
        let Some(host) = HOST.get() else { return };
        let Ok(mut env) = vm.attach_current_thread() else {
            return;
        };
        let res = env.with_local_frame(8, |env| -> jni::errors::Result<()> {
            let j_url = env.new_string(url)?;
            let cookies_json = serde_json::to_string(set_cookies).unwrap_or_else(|_| "[]".into());
            let j_cookies = env.new_string(&cookies_json)?;
            let _ = env.call_method(
                host.as_obj(),
                "setCookies",
                "(Ljava/lang/String;Ljava/lang/String;)V",
                &[JValue::Object(&j_url), JValue::Object(&j_cookies)],
            )?;
            Ok(())
        });
        if res.is_err() {
            let _ = env.exception_clear();
        }
    }

    fn clear(&self) {
        let Some(vm) = JVM.get() else { return };
        let Some(host) = HOST.get() else { return };
        let Ok(mut env) = vm.attach_current_thread() else {
            return;
        };
        let res = env.call_method(host.as_obj(), "clearCookies", "()V", &[]);
        if res.is_err() {
            let _ = env.exception_clear();
        }
    }
}

fn build_client(user: Username, pass: Password) -> Result<VtopClient, String> {
    let mut builder = VtopClient::builder();
    if JVM.get().is_some() && HOST.get().is_some() {
        builder = builder
            .transport(Arc::new(JniTransport))
            .cookie_store(Arc::new(JniCookieStore));
    }
    builder.with_credentials(user, pass).map_err(vtop_err_json)
}

fn now_epoch_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

#[derive(Serialize)]
struct BridgeResponse<T: Serialize> {
    ok: bool,
    data: Option<T>,
    error_kind: Option<String>,
    error: Option<String>,
}

fn ok_json<T: Serialize>(data: T) -> String {
    serde_json::to_string(&BridgeResponse {
        ok: true,
        data: Some(data),
        error_kind: None,
        error: None,
    })
    .unwrap_or_else(|e| err_json("SerializeError", e.to_string()))
}

fn err_json(kind: &str, msg: impl Into<String>) -> String {
    serde_json::to_string(&BridgeResponse::<serde_json::Value> {
        ok: false,
        data: None,
        error_kind: Some(kind.to_string()),
        error: Some(msg.into()),
    })
    .unwrap_or_else(|_| r#"{"ok":false,"error_kind":"Unknown","error":"JSON error"}"#.to_string())
}

fn vtop_err_json(err: VtopError) -> String {
    let kind = match &err {
        VtopError::OTPRequired(_, _) => "OTP_REQUIRED",
        VtopError::InvalidCredentials => "INVALID_CREDENTIALS",
        VtopError::SessionExpired => "SESSION_EXPIRED",
        VtopError::OtpExpired(_) => "OTP_EXPIRED",
        VtopError::NetworkError | VtopError::VtopUnavailable(_) => "NETWORK",
        _ => "VTOP_ERROR",
    };
    err_json(kind, err.to_string())
}

fn get_str(env: &mut JNIEnv, s: &JString) -> String {
    if s.is_null() {
        return String::new();
    }
    env.get_string(s)
        .map(|js| js.to_string_lossy().into_owned())
        .unwrap_or_default()
}

fn to_jstring(env: &mut JNIEnv, s: String) -> jstring {
    env.new_string(s)
        .map(|js| js.into_raw())
        .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeInit(
    env: JNIEnv,
    _class: JClass,
    host: JObject,
) {
    if JVM.get().is_none()
        && let Ok(vm) = env.get_java_vm()
    {
        let _ = JVM.set(vm);
    }
    if HOST.get().is_none()
        && !host.is_null()
        && let Ok(global) = env.new_global_ref(host)
    {
        let _ = HOST.set(global);
    }
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeIntermediateCaPem(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    to_jstring(&mut env, VITAP_INTERMEDIATE_CA_PEM.to_string())
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeLogin(
    mut env: JNIEnv,
    _class: JClass,
    username: JString,
    password: JString,
) -> jstring {
    let user_str = get_str(&mut env, &username);
    let pass_str = get_str(&mut env, &password);

    let result = RUNTIME.block_on(async {
        let user = Username::parse(&user_str).map_err(vtop_err_json)?;
        let pass = Password::parse(&pass_str).map_err(vtop_err_json)?;
        let mut client = build_client(user, pass)?;

        let login_res = client.login().await;
        let mut guard = CLIENT.write().await;
        *guard = Some(client);
        login_res.map_err(vtop_err_json)?;
        Ok::<String, String>(ok_json(true))
    });

    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeRestoreSession(
    mut env: JNIEnv,
    _class: JClass,
    username: JString,
    password: JString,
    session_json: JString,
) -> jstring {
    let user_str = get_str(&mut env, &username);
    let pass_str = get_str(&mut env, &password);
    let sess_str = get_str(&mut env, &session_json);

    let result = RUNTIME.block_on(async {
        let user = Username::parse(&user_str).map_err(vtop_err_json)?;
        let pass = Password::parse(&pass_str).map_err(vtop_err_json)?;
        let persisted: PersistedVtopSession = serde_json::from_str(&sess_str)
            .map_err(|e| err_json("INVALID_SESSION", format!("Invalid saved session: {e}")))?;
        let client = build_client(user, pass)?;
        client
            .restore_persisted_session(&persisted)
            .map_err(vtop_err_json)?;
        let mut guard = CLIENT.write().await;
        *guard = Some(client);
        Ok::<String, String>(ok_json(true))
    });

    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeExportSession(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let result = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let client = guard
            .as_ref()
            .ok_or_else(|| err_json("NO_CLIENT", "No active VTOP session."))?;
        let persisted = client.export_persisted_session(now_epoch_ms());
        Ok::<String, String>(ok_json(persisted))
    });
    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeSubmitOtp(
    mut env: JNIEnv,
    _class: JClass,
    otp_code: JString,
) -> jstring {
    let otp = get_str(&mut env, &otp_code);
    let result = RUNTIME.block_on(async {
        let mut guard = CLIENT.write().await;
        let client = guard
            .as_mut()
            .ok_or_else(|| err_json("NO_CLIENT", "No pending VTOP login."))?;
        client
            .submit_security_otp(&otp)
            .await
            .map_err(vtop_err_json)?;
        Ok::<String, String>(ok_json(true))
    });
    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeResendOtp(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let result = RUNTIME.block_on(async {
        let mut guard = CLIENT.write().await;
        let client = guard
            .as_mut()
            .ok_or_else(|| err_json("NO_CLIENT", "No pending VTOP login."))?;
        let issued_at = client.resend_security_otp().await.map_err(vtop_err_json)?;
        Ok::<String, String>(ok_json(issued_at))
    });
    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeReset(
    _env: JNIEnv,
    _class: JClass,
) {
    RUNTIME.block_on(async {
        let mut guard = CLIENT.write().await;
        if let Some(c) = guard.as_mut() {
            c.clear_session();
        }
        *guard = None;
    });
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeCookieHeader(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let cookie = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        guard
            .as_ref()
            .and_then(|c| c.cookie_header())
            .unwrap_or_default()
    });
    to_jstring(&mut env, cookie)
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeFetchPage(
    mut env: JNIEnv,
    _class: JClass,
    page: JString,
    semester_id: JString,
    arg1: JString,
    arg2: JString,
) -> jstring {
    let page_str = get_str(&mut env, &page);
    let sem_str = get_str(&mut env, &semester_id);
    let a1 = get_str(&mut env, &arg1);
    let a2 = get_str(&mut env, &arg2);

    let result = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let client = guard
            .as_ref()
            .ok_or_else(|| err_json("SESSION_EXPIRED", "Not authenticated"))?;

        let sem_opt = if sem_str.trim().is_empty() {
            None
        } else {
            Some(sem_str.as_str())
        };

        let out = match page_str.as_str() {
            "semesters" => ok_json(
                client
                    .fetch(&spec::SEMESTERS, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "attendance" => ok_json(
                client
                    .fetch(&spec::ATTENDANCE, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "attendance_detail" => ok_json(
                client
                    .fetch(
                        &spec::FULL_ATTENDANCE,
                        &Query {
                            semester: sem_opt,
                            args: &[("course_id", &a1), ("course_type", &a2)],
                        },
                    )
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "timetable" => ok_json(
                client
                    .fetch(&spec::TIMETABLE, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "profile" => ok_json(
                client
                    .fetch(&spec::PROFILE, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "marks" => ok_json(
                client
                    .fetch(&spec::MARKS, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "grade_history" => ok_json(
                client
                    .fetch(&spec::GRADE_HISTORY, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "exam_schedule" => ok_json(
                client
                    .fetch(&spec::EXAM_SCHEDULE, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "course_page_courses" => ok_json(
                client
                    .fetch(&spec::COURSE_PAGE_COURSES, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "course_page_classes" => ok_json(
                client
                    .fetch(
                        &spec::COURSE_PAGE_CLASSES,
                        &Query {
                            semester: sem_opt,
                            args: &[("course_id", &a1)],
                        },
                    )
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "course_page_detail" => ok_json(
                client
                    .fetch(
                        &spec::COURSE_PAGE_DETAIL,
                        &Query {
                            semester: sem_opt,
                            args: &[("erp_id", &a1), ("class_id", &a2)],
                        },
                    )
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "general_outing" => ok_json(
                client
                    .fetch(&spec::GENERAL_OUTING, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "weekend_outing" => ok_json(
                client
                    .fetch(&spec::WEEKEND_OUTING, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "biometrics" => ok_json(
                client
                    .fetch(
                        &spec::BIOMETRIC,
                        &Query {
                            semester: None,
                            args: &[("date", &a1)],
                        },
                    )
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "calendar" => ok_json(
                client
                    .fetch(&spec::ACADEMIC_CALENDAR, &Query::for_semester(&sem_str))
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "mentor" => ok_json(
                client
                    .fetch(&spec::MENTOR, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "faculty_directory" => ok_json(
                client
                    .fetch(&spec::FACULTY_DIRECTORY, &Query::NONE)
                    .await
                    .map_err(vtop_err_json)?,
            ),
            "faculty_detail" => ok_json(
                client
                    .fetch(
                        &spec::FACULTY_DETAIL,
                        &Query {
                            semester: None,
                            args: &[("emp_id", &a1)],
                        },
                    )
                    .await
                    .map_err(vtop_err_json)?,
            ),
            _ => err_json("UNKNOWN_PAGE", format!("Unknown page: {page_str}")),
        };
        Ok::<String, String>(out)
    });

    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeApplyWeekendOuting(
    mut env: JNIEnv,
    _class: JClass,
    place: JString,
    purpose: JString,
    date_str: JString,
    time_slot: JString,
    contact: JString,
) -> jstring {
    let place_s = get_str(&mut env, &place);
    let purpose_s = get_str(&mut env, &purpose);
    let date_s = get_str(&mut env, &date_str);
    let slot_s = get_str(&mut env, &time_slot);
    let contact_s = get_str(&mut env, &contact);

    let result = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let client = guard
            .as_ref()
            .ok_or_else(|| err_json("SESSION_EXPIRED", "Not authenticated"))?;
        let app = WeekendOutingApplication {
            place: place_s,
            purpose: purpose_s,
            date: OutingDate::parse(&date_s).map_err(vtop_err_json)?,
            time_slot: slot_s,
            contact_number: ContactNumber::parse(&contact_s).map_err(vtop_err_json)?,
        };
        let res = client.apply_weekend_outing(&app).await.map_err(vtop_err_json)?;
        Ok::<String, String>(ok_json(res))
    });
    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeApplyGeneralOuting(
    mut env: JNIEnv,
    _class: JClass,
    place: JString,
    purpose: JString,
    out_date: JString,
    out_hr: u8,
    out_min: u8,
    in_date: JString,
    in_hr: u8,
    in_min: u8,
) -> jstring {
    let place_s = get_str(&mut env, &place);
    let purpose_s = get_str(&mut env, &purpose);
    let out_d = get_str(&mut env, &out_date);
    let in_d = get_str(&mut env, &in_date);

    let result = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let client = guard
            .as_ref()
            .ok_or_else(|| err_json("SESSION_EXPIRED", "Not authenticated"))?;
        let app = GeneralOutingApplication {
            place: place_s,
            purpose: purpose_s,
            out_date: OutingDate::parse(&out_d).map_err(vtop_err_json)?,
            out_time: OutingTime::new(out_hr, out_min).map_err(vtop_err_json)?,
            in_date: OutingDate::parse(&in_d).map_err(vtop_err_json)?,
            in_time: OutingTime::new(in_hr, in_min).map_err(vtop_err_json)?,
        };
        let res = client.apply_general_outing(&app).await.map_err(vtop_err_json)?;
        Ok::<String, String>(ok_json(res))
    });
    to_jstring(&mut env, result.unwrap_or_else(|e| e))
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeDownloadCourseFile(
    mut env: JNIEnv,
    _class: JClass,
    path: JString,
) -> jbyteArray {
    let path_s = get_str(&mut env, &path);
    let bytes = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let Some(client) = guard.as_ref() else {
            return Vec::new();
        };
        let Ok(cfp) = CourseFilePath::parse(&path_s) else {
            return Vec::new();
        };
        client
            .course_page_file(&cfp)
            .await
            .map(|f| f.bytes)
            .unwrap_or_default()
    });
    env.byte_array_from_slice(&bytes)
        .map(|a| a.into_raw())
        .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeDownloadCoursePlan(
    mut env: JNIEnv,
    _class: JClass,
    semester_id: JString,
    class_id: JString,
) -> jbyteArray {
    let sem_s = get_str(&mut env, &semester_id);
    let cid_s = get_str(&mut env, &class_id);
    let bytes = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let Some(client) = guard.as_ref() else {
            return Vec::new();
        };
        let Ok(sem) = SemesterId::parse(&sem_s) else {
            return Vec::new();
        };
        client
            .course_plan(&sem, &cid_s)
            .await
            .map(|f| f.bytes)
            .unwrap_or_default()
    });
    env.byte_array_from_slice(&bytes)
        .map(|a| a.into_raw())
        .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "system" fn Java_com_vitap_pulse_vitap_1pulse_core_vtop_RustVtopBridge_nativeDownloadOutingPass(
    mut env: JNIEnv,
    _class: JClass,
    kind: JString,
    pass_id: JString,
) -> jbyteArray {
    let kind_s = get_str(&mut env, &kind);
    let id_s = get_str(&mut env, &pass_id);
    let bytes = RUNTIME.block_on(async {
        let guard = CLIENT.read().await;
        let Some(client) = guard.as_ref() else {
            return Vec::new();
        };
        let Ok(id) = OutingPassId::parse(&id_s) else {
            return Vec::new();
        };
        let k = match kind_s.to_lowercase().as_str() {
            "weekend" => OutingKind::Weekend,
            "vacation" => OutingKind::Vacation,
            _ => OutingKind::General,
        };
        client.outing_pass(k, &id).await.unwrap_or_default()
    });
    env.byte_array_from_slice(&bytes)
        .map(|a| a.into_raw())
        .unwrap_or(std::ptr::null_mut())
}
