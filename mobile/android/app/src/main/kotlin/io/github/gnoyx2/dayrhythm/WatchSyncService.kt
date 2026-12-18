package io.github.gnoyx2.dayrhythm

import android.content.Context
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService

class WatchSyncService : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        if (event.path == "/dayrhythm/request") {
            send(applicationContext, event.sourceNodeId)
        }
    }

    companion object {
        private fun preferences(context: Context) =
            context.getSharedPreferences("watch_sync", Context.MODE_PRIVATE)

        fun saveAndSend(context: Context, snapshot: String) {
            preferences(context).edit().putString("profile", snapshot).apply()
            send(context)
        }

        private fun send(context: Context, onlyNode: String? = null) {
            Wearable.getNodeClient(context).connectedNodes.addOnSuccessListener { nodes ->
                val payload = preferences(context).getString("profile", "{}")
                    .orEmpty().toByteArray(Charsets.UTF_8)
                for (node in nodes) {
                    if (node.isNearby && (onlyNode == null || onlyNode == node.id)) {
                        Wearable.getMessageClient(context)
                            .sendMessage(node.id, "/dayrhythm/profile", payload)
                    }
                }
            }
        }
    }
}
