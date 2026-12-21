use jni::JNIEnv;
use jni::objects::{JClass, JString};
use jni::sys::{jbyteArray, jstring};
use once_cell::sync::Lazy;
use serde::Serialize;
use std::time::{SystemTime, UNIX_EPOCH};
use tokio::runtime::Runtime;
use tokio::sync::RwLock;
use vtop_client::VtopClient;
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
        let mut client = VtopClient::builder()
            .with_credentials(user, pass)
            .map_err(vtop_err_json)?;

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
        let client = VtopClient::builder()
            .with_credentials(user, pass)
            .map_err(vtop_err_json)?;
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
