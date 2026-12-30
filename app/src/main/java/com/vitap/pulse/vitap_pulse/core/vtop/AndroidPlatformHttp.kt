package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import android.net.http.HttpEngine
import android.net.http.HttpException
import android.net.http.NetworkException
import android.net.http.UploadDataProvider
import android.net.http.UploadDataSink
import android.net.http.UrlRequest
import android.net.http.UrlResponseInfo
import android.os.Build
import androidx.annotation.RequiresApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.InterruptedIOException
import java.net.HttpURLConnection
import java.net.NoRouteToHostException
import java.net.SocketException
import java.net.URL
import java.net.UnknownHostException
import java.nio.ByteBuffer
import java.security.KeyStore
import java.security.cert.CertificateFactory
import java.util.Base64
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLException
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

private const val MAX_IN_MEMORY_BODY_BYTES = 16 * 1024 * 1024
private const val DEFAULT_READ_TIMEOUT_MS = 30_000
private const val DEFAULT_USER_AGENT =
    "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Mobile Safari/537.36"

@Serializable
private data class JniHttpEnvelope(
    val ok: Boolean,
    val status: Int = 0,
    val headers: List<List<String>> = emptyList(),
    val url: String = "",
    @SerialName("body_b64") val bodyB64: String = "",
    @SerialName("saved_size") val savedSize: Long? = null,
    @SerialName("error_kind") val errorKind: String? = null,
    val error: String? = null,
)

/**
 * Platform HTTP + RFC-6265 cookie bridge backing Rust `vtop-client` (`JniTransport` + `JniCookieStore`),
 * mirroring Vitap Mate's architecture: single-hop requests with redirects & cookies handled in Rust,
 * Cronet [HttpEngine] on Android 14+ with automatic [HttpURLConnection] fallback trusting system CAs +
 * VTOP's intermediate CA.
 */
object AndroidPlatformHttp {
    private val json = Json { ignoreUnknownKeys = true }

    @Volatile
    private var appContext: Context? = null

    @Volatile
    private var extraCaPem: String = ""

    @Volatile
    private var httpEngineFailed = false

    private val tlsFactory by lazy {
        System.setProperty("http.keepAliveDuration", "50000")
        val trust = buildTrustManager(extraCaPem)
        SSLContext.getInstance("TLS").apply { init(null, arrayOf(trust), null) }.socketFactory
    }

    private val httpEngineInstance: Any? by lazy {
        if (Build.VERSION.SDK_INT < 34 || httpEngineFailed) return@lazy null
        val ctx = appContext ?: return@lazy null
        runCatching { buildHttpEngine(ctx) }
            .onFailure { httpEngineFailed = true }
            .getOrNull()
    }

    fun init(context: Context, intermediateCaPem: String) {
        appContext = context.applicationContext
        if (intermediateCaPem.isNotBlank()) {
            extraCaPem = intermediateCaPem
        }
    }

    fun buildTrustManager(pem: String = extraCaPem): X509TrustManager {
        fun manager(store: KeyStore?): X509TrustManager =
            TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm())
                .apply { init(store) }
                .trustManagers
                .filterIsInstance<X509TrustManager>()
                .first()

        val store = KeyStore.getInstance(KeyStore.getDefaultType()).apply { load(null) }
        manager(null).acceptedIssuers.forEachIndexed { idx, ca ->
            store.setCertificateEntry("system$idx", ca)
        }
        if (pem.isNotBlank()) {
            val x509 = CertificateFactory.getInstance("X.509")
            x509.generateCertificates(pem.byteInputStream()).forEachIndexed { idx, ca ->
                store.setCertificateEntry("extra$idx", ca)
            }
        }
        return manager(store)
    }

    @Suppress("unused") // Called from Rust via JNI
    fun cookieHeaderFor(url: String): String? = VtopCookies.cookie(url)

    @Suppress("unused") // Called from Rust via JNI
    fun setCookies(url: String, setCookiesJson: String) {
        val list = runCatching { json.decodeFromString<List<String>>(setCookiesJson) }.getOrDefault(emptyList())
        if (list.isNotEmpty()) {
            VtopCookies.setCookies(url, list)
            VtopCookies.flush()
        }
    }

    @Suppress("unused") // Called from Rust via JNI
    fun clearCookies() {
        VtopCookies.clear()
    }

    @Suppress("unused") // Called from Rust via JNI
    fun sendHttp(
        method: String,
        url: String,
        headersJson: String,
        body: ByteArray,
        timeoutMs: Long,
        connectTimeoutMs: Long,
        downloadTo: String?,
    ): String {
        val reqHeaders = runCatching {
            json.decodeFromString<List<List<String>>>(headersJson)
                .mapNotNull { pair ->
                    if (pair.size >= 2) pair[0] to pair[1] else null
                }
        }.getOrDefault(emptyList())

        return runCatching {
            if (Build.VERSION.SDK_INT >= 34 && !httpEngineFailed && httpEngineInstance != null) {
                runCatching {
                    runBlocking {
                        exchangeViaHttpEngine(
                            engine = httpEngineInstance as HttpEngine,
                            method = method,
                            url = url,
                            headers = reqHeaders,
                            body = body,
                            timeoutMs = timeoutMs,
                            downloadTo = downloadTo,
                        )
                    }
                }.getOrElse { err ->
                    if (err is IllegalStateException || err is UnsupportedOperationException) {
                        httpEngineFailed = true
                        exchangeViaUrlConnection(method, url, reqHeaders, body, timeoutMs, connectTimeoutMs, downloadTo)
                    } else {
                        throw err
                    }
                }
            } else {
                exchangeViaUrlConnection(method, url, reqHeaders, body, timeoutMs, connectTimeoutMs, downloadTo)
            }
        }.fold(
            onSuccess = { json.encodeToString(it) },
            onFailure = { err ->
                val kind = when (err) {
                    is TransportTimeoutException -> "TIMEOUT"
                    is TransportConnectException -> "CONNECT"
                    is InterruptedIOException -> "TIMEOUT"
                    is SocketException, is UnknownHostException, is NoRouteToHostException, is SSLException -> "CONNECT"
                    else -> "OTHER"
                }
                val msg = "${err::class.java.simpleName}: ${err.message ?: "HTTP failed"}"
                json.encodeToString(JniHttpEnvelope(ok = false, errorKind = kind, error = msg))
            },
        )
    }

    private fun exchangeViaUrlConnection(
        method: String,
        url: String,
        headers: List<Pair<String, String>>,
        body: ByteArray,
        timeoutMs: Long,
        connectTimeoutMs: Long,
        downloadTo: String?,
    ): JniHttpEnvelope {
        val conn = URL(url).openConnection() as HttpURLConnection
        try {
            (conn as? HttpsURLConnection)?.sslSocketFactory = tlsFactory
            conn.instanceFollowRedirects = false
            conn.useCaches = false
            conn.connectTimeout = if (connectTimeoutMs <= 0L) 15_000 else connectTimeoutMs.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
            conn.readTimeout = if (timeoutMs <= 0L) DEFAULT_READ_TIMEOUT_MS else timeoutMs.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
            conn.requestMethod = method
            headers.forEach { (k, v) -> conn.addRequestProperty(k, v) }
            if (headers.none { it.first.equals("user-agent", ignoreCase = true) }) {
                conn.setRequestProperty("User-Agent", DEFAULT_USER_AGENT)
            }
            if (body.isNotEmpty() && method != "GET" && method != "HEAD") {
                conn.doOutput = true
                conn.setFixedLengthStreamingMode(body.size)
                conn.outputStream.use { it.write(body) }
            }
            val code = conn.responseCode
            val respHeaders = conn.headerFields.flatMap { (name, values) ->
                if (name == null) emptyList() else values.map { listOf(name, it) }
            }
            val stream = (if (code >= 400) conn.errorStream else conn.inputStream) ?: ByteArray(0).inputStream()
            return stream.use { input ->
                if (downloadTo != null) {
                    val target = File(downloadTo)
                    target.parentFile?.mkdirs()
                    val written = try {
                        target.outputStream().use { input.copyTo(it) }
                    } catch (e: Throwable) {
                        target.delete()
                        throw e
                    }
                    JniHttpEnvelope(ok = true, status = code, headers = respHeaders, url = url, savedSize = written)
                } else {
                    val bytes = readBounded(input, MAX_IN_MEMORY_BODY_BYTES)
                    val b64 = Base64.getEncoder().encodeToString(bytes)
                    JniHttpEnvelope(ok = true, status = code, headers = respHeaders, url = url, bodyB64 = b64)
                }
            }
        } finally {
            conn.disconnect()
        }
    }

    @RequiresApi(34)
    private fun buildHttpEngine(context: Context): HttpEngine =
        HttpEngine.Builder(context)
            .setUserAgent(DEFAULT_USER_AGENT)
            .setEnableQuic(true)
            .setEnableHttp2(true)
            .setEnableBrotli(true)
            .setEnableHttpCache(HttpEngine.Builder.HTTP_CACHE_DISABLED, 0)
            .build()

    @RequiresApi(34)
    private suspend fun exchangeViaHttpEngine(
        engine: HttpEngine,
        method: String,
        url: String,
        headers: List<Pair<String, String>>,
        body: ByteArray,
        timeoutMs: Long,
        downloadTo: String?,
    ): JniHttpEnvelope {
        val effectiveTimeout = if (timeoutMs <= 0L) DEFAULT_READ_TIMEOUT_MS.toLong() else timeoutMs
        return withTimeoutOrNull(effectiveTimeout) {
            suspendCancellableCoroutine { continuation ->
                val bodyOut = ByteArrayOutputStream()
                val target = downloadTo?.let(::File)
                var fileStream: FileOutputStream? = null
                var savedBytes = 0L
                val settled = AtomicBoolean(false)
                val executor = Dispatchers.IO.asExecutor()

                fun closeFile() {
                    val s = fileStream ?: return
                    fileStream = null
                    runCatching { s.close() }
                }

                fun fail(err: Throwable, req: UrlRequest? = null) {
                    closeFile()
                    target?.delete()
                    req?.cancel()
                    if (settled.compareAndSet(false, true) && continuation.isActive) {
                        continuation.resumeWithException(err)
                    }
                }

                fun finish(info: UrlResponseInfo, whole: Boolean) {
                    if (whole) {
                        val s = fileStream
                        fileStream = null
                        try {
                            s?.close()
                        } catch (e: IOException) {
                            fail(e)
                            return
                        }
                    } else {
                        closeFile()
                    }
                    if (!settled.compareAndSet(false, true) || !continuation.isActive) {
                        if (whole) target?.delete()
                        return
                    }
                    val decoded = whole && info.headers.asList.any { it.key.equals("content-encoding", true) }
                    val respHeaders = info.headers.asList
                        .filterNot {
                            decoded && (it.key.equals("content-encoding", true) || it.key.equals("content-length", true))
                        }
                        .map { listOf(it.key, it.value) }
                    val saving = target != null && whole
                    val b64 = if (saving) "" else Base64.getEncoder().encodeToString(bodyOut.toByteArray())
                    continuation.resume(
                        JniHttpEnvelope(
                            ok = true,
                            status = info.httpStatusCode,
                            headers = respHeaders,
                            url = url,
                            bodyB64 = b64,
                            savedSize = if (saving) savedBytes else null,
                        ),
                    )
                }

                val callback = object : UrlRequest.Callback {
                    override fun onRedirectReceived(r: UrlRequest, info: UrlResponseInfo, location: String) {
                        r.cancel()
                        finish(info, whole = false)
                    }

                    override fun onResponseStarted(r: UrlRequest, info: UrlResponseInfo) {
                        if (target != null) {
                            try {
                                target.parentFile?.mkdirs()
                                fileStream = FileOutputStream(target)
                            } catch (e: IOException) {
                                fail(e, r)
                                return
                            }
                        }
                        r.read(ByteBuffer.allocateDirect(if (target != null) 64 * 1024 else 16 * 1024))
                    }

                    override fun onReadCompleted(r: UrlRequest, info: UrlResponseInfo, buffer: ByteBuffer) {
                        buffer.flip()
                        val fs = fileStream
                        if (fs != null) {
                            try {
                                val ch = fs.channel
                                while (buffer.hasRemaining()) {
                                    val w = ch.write(buffer)
                                    if (w <= 0) throw IOException("short write to download file")
                                    savedBytes += w
                                }
                            } catch (e: IOException) {
                                fail(e, r)
                                return
                            }
                        } else {
                            val chunkSize = buffer.remaining()
                            if (bodyOut.size() + chunkSize > MAX_IN_MEMORY_BODY_BYTES) {
                                fail(IOException("response body exceeds $MAX_IN_MEMORY_BODY_BYTES bytes"), r)
                                return
                            }
                            val scratch = ByteArray(chunkSize)
                            buffer.get(scratch)
                            bodyOut.write(scratch)
                        }
                        buffer.clear()
                        r.read(buffer)
                    }

                    override fun onSucceeded(r: UrlRequest, info: UrlResponseInfo) {
                        finish(info, whole = true)
                    }

                    override fun onFailed(r: UrlRequest, info: UrlResponseInfo?, error: HttpException) {
                        val mapped = if (error is NetworkException && (
                                error.errorCode == NetworkException.ERROR_TIMED_OUT ||
                                    error.errorCode == NetworkException.ERROR_CONNECTION_TIMED_OUT
                                )
                        ) {
                            TransportTimeoutException(error.message ?: "Request timed out")
                        } else if (error is NetworkException) {
                            TransportConnectException(error.message ?: "Connection failed")
                        } else {
                            IOException(error.message ?: "HttpEngine failure", error)
                        }
                        fail(mapped, r)
                    }

                    override fun onCanceled(r: UrlRequest, info: UrlResponseInfo?) {
                        if (info != null && info.httpStatusCode in 300..399) {
                            finish(info, whole = false)
                        } else if (settled.compareAndSet(false, true) && continuation.isActive) {
                            closeFile()
                            target?.delete()
                            continuation.resumeWithException(TransportConnectException("Request cancelled"))
                        }
                    }
                }

                val builder = engine.newUrlRequestBuilder(url, executor, callback)
                    .setHttpMethod(method)
                    .setDirectExecutorAllowed(true)

                headers.forEach { (k, v) -> builder.addHeader(k, v) }
                if (body.isNotEmpty() && method != "GET" && method != "HEAD") {
                    builder.setUploadDataProvider(BytesUploadDataProvider(body), executor)
                }

                val urlRequest = builder.build()
                continuation.invokeOnCancellation {
                    urlRequest.cancel()
                    closeFile()
                    target?.delete()
                }
                urlRequest.start()
            }
        } ?: throw TransportTimeoutException("timed out after $effectiveTimeout ms")
    }

    @RequiresApi(34)
    private class BytesUploadDataProvider(private val data: ByteArray) : UploadDataProvider() {
        private var offset = 0
        override fun getLength(): Long = data.size.toLong()
        override fun read(sink: UploadDataSink, buffer: ByteBuffer) {
            val count = minOf(buffer.remaining(), data.size - offset)
            buffer.put(data, offset, count)
            offset += count
            sink.onReadSucceeded(false)
        }

        override fun rewind(sink: UploadDataSink) {
            offset = 0
            sink.onRewindSucceeded()
        }
    }

    private fun readBounded(input: InputStream, maxBytes: Int): ByteArray {
        val out = ByteArrayOutputStream()
        val buf = ByteArray(8 * 1024)
        var total = 0
        while (true) {
            val n = input.read(buf)
            if (n < 0) break
            total += n
            if (total > maxBytes) throw IOException("response body exceeds $maxBytes bytes")
            out.write(buf, 0, n)
        }
        return out.toByteArray()
    }

    private class TransportTimeoutException(message: String) : IOException(message)
    private class TransportConnectException(message: String) : IOException(message)
}
