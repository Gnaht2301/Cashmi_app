package com.thangmai.cashmi

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * CashmWidget — Carbon Gold (Design J)
 * ──────────────────────────────────────────────────────
 * Hiển thị:
 *   balance      → tổng số dư (trắng, to)
 *   today        → chi hôm nay (đỏ)
 *   top          → % còn lại trong tháng (vàng) — thay top category
 *   updated      → giờ cập nhật
 *   progress     → % ngân sách đã dùng (progress bar vàng)
 *   progress_text→ "XX% đã dùng"
 *
 * Đẩy dữ liệu từ Flutter (home_widget_service.dart):
 *   HomeWidget.saveWidgetData('balance',       '9,850,000₫')
 *   HomeWidget.saveWidgetData('today_expense', '235,000₫')
 *   HomeWidget.saveWidgetData('top_categories','62%')   ← % còn lại
 *   HomeWidget.saveWidgetData('updated_at',    '09:41')
 *   HomeWidget.saveWidgetData('percent',       38)      ← % đã dùng
 *   HomeWidget.updateWidget(name: 'CashmWidget')
 */
class CashmWidget : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val data = HomeWidgetPlugin.getData(context)

        val balance  = data.getString("balance",        "\u20ab0")   ?: "\u20ab0"
        val today    = data.getString("today_expense",  "\u20ab0")   ?: "\u20ab0"
        val remain   = data.getString("top_categories", "\u2014")    ?: "\u2014"
        val updated  = data.getString("updated_at",     "--:--")     ?: "--:--"
        val percent  = data.getInt("percent", 0).coerceIn(0, 100)

        val launchIntent: Intent = context.packageManager
            .getLaunchIntentForPackage(context.packageName) ?: return

        launchIntent.flags =
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP

        val pending: PendingIntent = PendingIntent.getActivity(
            context, 0, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_layout)

            views.setTextViewText(R.id.balance,       balance)
            views.setTextViewText(R.id.today,         today)
            views.setTextViewText(R.id.top,           remain)
            views.setTextViewText(R.id.updated,       updated)
            views.setTextViewText(R.id.progress_text, "$percent% \u0111\u00e3 d\u00f9ng")
            views.setProgressBar(R.id.progress, 100, percent, false)
            views.setOnClickPendingIntent(R.id.widget_root, pending)

            appWidgetManager.updateAppWidget(id, views)
        }
    }
}