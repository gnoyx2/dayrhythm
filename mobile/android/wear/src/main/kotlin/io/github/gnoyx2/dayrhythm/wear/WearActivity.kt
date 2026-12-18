package io.github.gnoyx2.dayrhythm.wear

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.google.android.gms.wearable.MessageClient
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import java.time.LocalDate
import kotlin.math.PI
import kotlin.math.roundToInt
import kotlin.math.sin
import org.json.JSONObject

class WearActivity : Activity(), MessageClient.OnMessageReceivedListener {
    private val preferences by lazy { getSharedPreferences("watch_profile", MODE_PRIVATE) }
    private lateinit var summary: LinearLayout
    private lateinit var status: TextView
    private val labels = listOf("신체", "감성", "지성")
    private val periods = listOf(21, 28, 33)
    private val colors = listOf(0xffffab96, 0xff93dfb6, 0xffb3c3ff)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(24), dp(22), dp(24), dp(24))
        }
        summary = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }
        status = label("", 12f, 0xffb9c9c2)
        layout.addView(summary)
        layout.addView(Button(this).apply {
            text = "동기화"
            setOnClickListener { requestProfile() }
        })
        layout.addView(status)
        setContentView(ScrollView(this).apply {
            isFillViewport = true
            addView(layout)
        })
    }

    override fun onStart() {
        super.onStart()
        Wearable.getMessageClient(this).addListener(this)
        render()
        requestProfile()
    }

    override fun onStop() {
        Wearable.getMessageClient(this).removeListener(this)
        super.onStop()
    }

    override fun onMessageReceived(event: MessageEvent) {
        if (event.path != "/dayrhythm/profile") return
        val snapshot = event.data.toString(Charsets.UTF_8)
        if (runCatching { JSONObject(snapshot) }.isFailure) return
        preferences.edit().putString("profile", snapshot).apply()
        status.text = ""
        render()
    }

    private fun requestProfile() {
        Wearable.getNodeClient(this).connectedNodes.addOnSuccessListener { nodes ->
            val nearby = nodes.filter { it.isNearby }
            status.text = if (nearby.isEmpty()) "폰과 연결해 주세요" else ""
            for (node in nearby) {
                Wearable.getMessageClient(this)
                    .sendMessage(node.id, "/dayrhythm/request", ByteArray(0))
            }
        }.addOnFailureListener { status.text = "폰과 연결해 주세요" }
    }

    private fun render() {
        summary.removeAllViews()
        val profile = runCatching {
            JSONObject(preferences.getString("profile", "{}") ?: "{}")
        }.getOrNull()
        if (profile == null || !profile.has("birthDay")) {
            summary.addView(label("데이리듬", 16f, 0xff93dfb6))
            summary.addView(label("폰에서 프로필을 선택해 주세요.", 13f))
            return
        }
        val today = LocalDate.now()
        val age = today.toEpochDay().toInt() - profile.getInt("birthDay")
        summary.addView(label("${today.monthValue}월 ${today.dayOfMonth}일", 12f, 0xffb9c9c2))
        summary.addView(label(profile.optString("name"), 18f))
        if (age < 0) {
            summary.addView(label("태어나기 전 날짜예요.", 13f))
            return
        }
        for ((i, period) in periods.withIndex()) {
            val percent = (100 * sin(2 * PI * age / period)).roundToInt()
            summary.addView(label("${labels[i]} $percent%", 16f, colors[i]))
        }
        val next = (0..14).firstNotNullOfOrNull { offset ->
            val risks = periods.mapIndexedNotNull { index, period ->
                val day = age + offset
                val crossing = (2 * day + period - 1) / period
                if (day > 0 && crossing * period < 2 * (day + 1)) {
                    val kind = if (crossing % 2 == 0) "큰" else "작은"
                    "${labels[index]} $kind"
                } else null
            }
            if (risks.isEmpty()) null else {
                val date = today.plusDays(offset.toLong())
                "${date.monthValue}/${date.dayOfMonth} ${risks.joinToString(" · ")} 위험일"
            }
        }
        if (next != null) summary.addView(label(next, 12f, 0xffffd4a1))
    }

    private fun label(value: String, size: Float, color: Long = Color.WHITE.toLong()) =
        TextView(this).apply {
            text = value
            textSize = size
            gravity = Gravity.CENTER
            setTextColor(color.toInt())
        }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()
}
