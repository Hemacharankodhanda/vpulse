package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.Color
import android.util.Base64
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Automatic Neural-Network Solver for VIT-AP VTOP 200x40 CAPTCHAs.
 *
 * Ports the exact saturation extraction, 6-character windowing, binarization,
 * and 528x32 matrix dot-product from `captcha_solver.dart` / `weights.json`.
 */
class VtopCaptchaSolver private constructor(
    private val weights: List<List<Double>>,
    private val biases: List<Double>,
) {
    fun solveFromBase64(base64Data: String): String {
        val cleanB64 = if (base64Data.contains(",")) {
            base64Data.substringAfter(",")
        } else {
            base64Data
        }
        val sanitized = cleanB64.replace(Regex("\\s+"), "")
        val bytes = Base64.decode(sanitized, Base64.DEFAULT)
        return solveFromBytes(bytes)
    }

    fun solveFromBytes(bytes: ByteArray): String {
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: throw VtopParseException("Failed to decode VTOP CAPTCHA image bytes.")

        val width = bitmap.width
        val height = bitmap.height

        val saturate = IntArray(width * height)
        var idx = 0
        for (y in 0 until height) {
            for (x in 0 until width) {
                val px = bitmap.getPixel(x, y)
                val r = Color.red(px).toDouble()
                val g = Color.green(px).toDouble()
                val b = Color.blue(px).toDouble()
                val maxVal = max(r, max(g, b))
                val minVal = min(r, min(g, b))
                saturate[idx++] = if (maxVal > 0.0) {
                    ((maxVal - minVal) * 255.0 / maxVal).roundToInt()
                } else {
                    0
                }
            }
        }
        bitmap.recycle()

        val blsData = Array(40) { row ->
            val start = row * 200
            if (start + 200 <= saturate.size) {
                saturate.copyOfRange(start, start + 200)
            } else {
                IntArray(200)
            }
        }

        val out = StringBuilder(6)
        for (i in 0 until 6) {
            val x1 = (i + 1) * 25 + 2
            val y1 = 7 + 5 * (i % 2) + 1
            val x2 = (i + 2) * 25 + 1
            val y2 = 35 - 5 * ((i + 1) % 2)

            var sumPixels = 0.0
            var totalPixels = 0
            for (y in y1 until min(y2, blsData.size)) {
                val row = blsData[y]
                if (x1 < row.size && x2 <= row.size) {
                    for (x in x1 until x2) {
                        sumPixels += row[x]
                        totalPixels++
                    }
                }
            }
            if (totalPixels == 0) continue

            val avg = sumPixels / totalPixels
            val flattened = DoubleArray(totalPixels)
            var fIdx = 0
            for (y in y1 until min(y2, blsData.size)) {
                val row = blsData[y]
                if (x1 < row.size && x2 <= row.size) {
                    for (x in x1 until x2) {
                        flattened[fIdx++] = if (row[x] > avg) 1.0 else 0.0
                    }
                }
            }

            var maxIdx = 0
            var maxScore = Double.NEGATIVE_INFINITY
            for (col in 0 until 32) {
                var sum = biases[col]
                val limit = min(flattened.size, weights.size)
                for (k in 0 until limit) {
                    if (flattened[k] == 1.0) {
                        sum += weights[k][col]
                    }
                }
                if (sum > maxScore) {
                    maxScore = sum
                    maxIdx = col
                }
            }
            out.append(LABEL_TXT[maxIdx])
        }

        return out.toString()
    }

    @Serializable
    private data class WeightsPayload(
        val weights: List<List<Double>>,
        val biases: List<Double>,
    )

    companion object {
        private const val LABEL_TXT = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
        @Volatile
        private var instance: VtopCaptchaSolver? = null

        fun getOrInit(context: Context): VtopCaptchaSolver {
            instance?.let { return it }
            synchronized(this) {
                instance?.let { return it }
                val rawJson = context.assets.open("captcha/weights.json")
                    .bufferedReader()
                    .use { it.readText() }
                val payload = Json { ignoreUnknownKeys = true }
                    .decodeFromString<WeightsPayload>(rawJson)
                return VtopCaptchaSolver(payload.weights, payload.biases).also {
                    instance = it
                }
            }
        }
    }
}
