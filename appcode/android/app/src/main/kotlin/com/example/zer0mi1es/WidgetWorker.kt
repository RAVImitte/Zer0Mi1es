package com.example.zer0mi1es

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout

/**
 * Runs the app's own code without showing the app, then stops it again.
 *
 * The home_widget plugin has one of these too. It finds the code through a
 * saved number that goes stale after an app update, after which taps silently
 * do nothing. This one looks it up by name.
 */
class WidgetWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val job = inputData.getString(JOB) ?: return Result.failure()
        val data = HomeWidgetPlugin.getData(applicationContext)
        val sends = job != REFRESH
        val result = when {
            // The phone stopped us half-way. It may have gone, so do not repeat it.
            sends && runAttemptCount > 0 -> "unsure"
            else -> try {
                oneAtATime.withLock { withTimeout(45_000) { runDart(job) } }
            } catch (e: TimeoutCancellationException) {
                "unsure"
            } catch (e: Exception) {
                Log.w("ZeroMilesWidget", "$job did not run", e)
                "failed"
            }
        }
        Log.i("ZeroMilesWidget", "$job: $result")
        if (sends) {
            WidgetSend.set(data, job, result)
            PartnerWidgetProvider.redraw(applicationContext)
            if (result == "sent") {
                delay(5_000)
                WidgetSend.clear(data)
                PartnerWidgetProvider.redraw(applicationContext)
            }
        }
        return Result.success()
    }

    private suspend fun runDart(job: String): String = withContext(Dispatchers.Main) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        val engine = FlutterEngine(applicationContext)
        try {
            val done = CompletableDeferred<String>()
            MethodChannel(engine.dartExecutor.binaryMessenger, "zeromiles/widget")
                .setMethodCallHandler { call, reply ->
                    when (call.method) {
                        "job" -> reply.success(job)
                        "done" -> {
                            reply.success(null)
                            done.complete(call.arguments as? String ?: "failed")
                        }
                        else -> reply.notImplemented()
                    }
                }
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "widgetMain"),
            )
            done.await()
        } finally {
            engine.destroy()
        }
    }

    companion object {
        /** Two at once could each renew the same sign-in. */
        private val oneAtATime = Mutex()

        private const val JOB = "job"
        private const val REFRESH = "refresh"
        private const val OLD = 25 * 60_000L
        private const val PAUSE = 10 * 60_000L

        fun send(context: Context, type: String) {
            val work = OneTimeWorkRequestBuilder<WidgetWorker>().setInputData(workDataOf(JOB to type))
            // Before Android 12 this would need a notification of its own.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                work.setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
            }
            WorkManager.getInstance(context)
                .enqueueUniqueWork("widget_send", ExistingWorkPolicy.REPLACE, work.build())
        }

        fun refreshIfOld(context: Context, data: SharedPreferences) {
            if (data.getString("w_state", null) != "ready") return
            val now = System.currentTimeMillis()
            fun since(key: String) = now - (data.getString(key, null)?.toLongOrNull() ?: 0)
            if (since("w_synced") < OLD || since("w_tried") < PAUSE) return
            data.edit().putString("w_tried", "$now").apply()
            refresh(context)
        }

        fun refresh(context: Context) {
            WorkManager.getInstance(context).enqueueUniqueWork(
                "widget_refresh",
                ExistingWorkPolicy.KEEP,
                OneTimeWorkRequestBuilder<WidgetWorker>()
                    .setInputData(workDataOf(JOB to REFRESH))
                    .setConstraints(
                        Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build(),
                    )
                    .build(),
            )
        }
    }
}
