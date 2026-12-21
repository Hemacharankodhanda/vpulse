package com.vitap.pulse.vitap_pulse.core.storage

import android.content.Context
import android.content.Intent
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import com.vitap.pulse.vitap_pulse.core.model.DownloadCategory
import com.vitap.pulse.vitap_pulse.core.model.DownloadedItem
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

class DownloadsRepository(private val context: Context) {

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    private val downloadsDir: File
        get() = File(context.filesDir, "downloads").apply { mkdirs() }

    private val indexFile: File
        get() = File(downloadsDir, "index.json")

    suspend fun loadAll(): List<DownloadedItem> = withContext(Dispatchers.IO) {
        if (!indexFile.exists()) return@withContext emptyList()
        val items = runCatching {
            json.decodeFromString<List<DownloadedItem>>(indexFile.readText())
        }.getOrDefault(emptyList())
        items.filter { File(it.filePath).exists() }
            .sortedByDescending { it.downloadedAtEpochMs }
    }

    suspend fun saveFile(
        id: String,
        title: String,
        subtitle: String,
        courseName: String,
        fileName: String,
        bytes: ByteArray,
        category: DownloadCategory,
    ): DownloadedItem = withContext(Dispatchers.IO) {
        val safeName = fileName.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val target = File(downloadsDir, safeName)
        target.writeBytes(bytes)

        val item = DownloadedItem(
            id = id,
            title = title,
            subtitle = subtitle,
            courseName = courseName,
            fileName = safeName,
            filePath = target.absolutePath,
            category = category,
            sizeBytes = bytes.size.toLong(),
            downloadedAtEpochMs = System.currentTimeMillis(),
        )

        val current = loadAll().filterNot { it.id == item.id }.toMutableList()
        current.add(0, item)
        indexFile.writeText(json.encodeToString(current))
        item
    }

    suspend fun deleteItem(id: String): List<DownloadedItem> = withContext(Dispatchers.IO) {
        val current = loadAll().toMutableList()
        val target = current.firstOrNull { it.id == id }
        if (target != null) {
            runCatching { File(target.filePath).delete() }
            current.remove(target)
            indexFile.writeText(json.encodeToString(current))
        }
        current
    }

    fun openFile(item: DownloadedItem): Boolean {
        val file = File(item.filePath)
        if (!file.exists()) return false
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val ext = file.extension.lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/pdf"
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching {
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    fun shareFile(item: DownloadedItem): Boolean {
        val file = File(item.filePath)
        if (!file.exists()) return false
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val ext = file.extension.lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, item.title)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val chooser = Intent.createChooser(intent, "Share ${item.title}").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching {
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }
}
