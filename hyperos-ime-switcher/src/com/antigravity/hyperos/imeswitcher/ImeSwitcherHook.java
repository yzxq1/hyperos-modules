package com.antigravity.hyperos.imeswitcher;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.res.Resources;
import android.os.Binder;
import android.os.Handler;
import android.os.UserHandle;
import android.provider.Settings;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;

import java.util.List;

import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

public class ImeSwitcherHook implements IXposedHookLoadPackage {

    private static final String TAG = "HyperOSImeSwitcher";
    private static final String CHANNEL_ID = "hyperos_ime_switcher_channel";
    private static final String ACTION_PICK_IME = "com.antigravity.hyperos.imeswitcher.ACTION_PICK_IME";
    private static final int NOTIF_ID = 0x494D4553; // "IMES"
    private static final int IME_VISIBLE = 0x2;

    private volatile boolean mInitialized = false;
    private volatile boolean mLastVisible = false;
    private volatile int mLastDisplayId = 0;

    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) {
        if (!"android".equals(lpparam.packageName) || !"android".equals(lpparam.processName)) {
            return;
        }

        try {
            Class<?> immsClass = XposedHelpers.findClass(
                    "com.android.server.inputmethod.InputMethodManagerService",
                    lpparam.classLoader);

            XposedHelpers.findAndHookMethod(
                    immsClass,
                    "updateSystemUiLocked",
                    int.class, int.class, int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) {
                            try {
                                int vis = (Integer) param.args[0];
                                int displayId = (Integer) param.args[2];
                                boolean visible = (vis & IME_VISIBLE) != 0;

                                if (visible == mLastVisible && mInitialized) {
                                    return;
                                }
                                mLastVisible = visible;
                                mLastDisplayId = displayId;

                                final Object imms = param.thisObject;
                                final Context context = (Context) XposedHelpers.getObjectField(imms, "mContext");
                                final Handler handler = (Handler) XposedHelpers.getObjectField(imms, "mHandler");
                                if (context == null || handler == null) {
                                    return;
                                }

                                final boolean show = visible;
                                handler.post(new Runnable() {
                                    @Override
                                    public void run() {
                                        updateNotification(imms, context, show);
                                    }
                                });
                            } catch (Throwable t) {
                                XposedBridge.log(TAG + ": error in updateSystemUiLocked hook: " + t);
                            }
                        }
                    });

            XposedBridge.log(TAG + ": successfully hooked InputMethodManagerService.updateSystemUiLocked");
        } catch (Throwable t) {
            XposedBridge.log(TAG + ": failed to hook InputMethodManagerService: " + t);
        }
    }

    private void ensureInitialized(final Object imms, final Context context) {
        if (mInitialized) {
            return;
        }
        synchronized (this) {
            if (mInitialized) {
                return;
            }
            try {
                NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm != null) {
                    NotificationChannel channel = new NotificationChannel(
                            CHANNEL_ID,
                            "选择输入法",
                            NotificationManager.IMPORTANCE_LOW);
                    channel.setShowBadge(false);
                    nm.createNotificationChannel(channel);
                }

                IntentFilter filter = new IntentFilter(ACTION_PICK_IME);
                BroadcastReceiver receiver = new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context ctx, Intent intent) {
                        long token = Binder.clearCallingIdentity();
                        try {
                            // Collapse notification shade first
                            try {
                                Object sbm = ctx.getSystemService("statusbar");
                                if (sbm != null) {
                                    XposedHelpers.callMethod(sbm, "collapsePanels");
                                }
                            } catch (Throwable ignored) {
                            }

                            // Show native system IME picker dialog
                            XposedHelpers.callMethod(imms, "showInputMethodPickerFromSystem", 0, mLastDisplayId);
                        } catch (Throwable t) {
                            XposedBridge.log(TAG + ": error showing IME picker: " + t);
                        } finally {
                            Binder.restoreCallingIdentity(token);
                        }
                    }
                };

                // Android 14+ requires RECEIVER_NOT_EXPORTED (4) or RECEIVER_EXPORTED (2)
                try {
                    context.registerReceiver(receiver, filter, 4 /* Context.RECEIVER_NOT_EXPORTED */);
                } catch (Throwable t) {
                    context.registerReceiver(receiver, filter);
                }

                mInitialized = true;
                XposedBridge.log(TAG + ": initialized notification channel and broadcast receiver");
            } catch (Throwable t) {
                XposedBridge.log(TAG + ": ensureInitialized error: " + t);
            }
        }
    }

    private void updateNotification(Object imms, Context context, boolean show) {
        long token = Binder.clearCallingIdentity();
        try {
            ensureInitialized(imms, context);
            NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) {
                return;
            }

            if (!show) {
                nm.cancel(NOTIF_ID);
                return;
            }

            String imeLabel = getCurrentImeLabel(context);
            String contentText = (imeLabel != null && !imeLabel.isEmpty())
                    ? ("当前：" + imeLabel + "（点击切换）")
                    : "点击切换输入法";

            Intent pickIntent = new Intent(ACTION_PICK_IME);
            pickIntent.setPackage("android");
            PendingIntent pi = PendingIntent.getBroadcast(
                    context,
                    0,
                    pickIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

            int iconRes = resolveImeIcon(context);

            Notification notification = new Notification.Builder(context, CHANNEL_ID)
                    .setSmallIcon(iconRes)
                    .setContentTitle("选择输入法")
                    .setContentText(contentText)
                    .setOngoing(true)
                    .setAutoCancel(false)
                    .setContentIntent(pi)
                    .setVisibility(Notification.VISIBILITY_PUBLIC)
                    .setCategory(Notification.CATEGORY_SYSTEM)
                    .build();

            nm.notify(NOTIF_ID, notification);
        } catch (Throwable t) {
            XposedBridge.log(TAG + ": updateNotification error: " + t);
        } finally {
            Binder.restoreCallingIdentity(token);
        }
    }

    private int resolveImeIcon(Context context) {
        try {
            Resources res = context.getResources();
            int id = res.getIdentifier("ic_ime_switcher_new", "drawable", "android");
            if (id != 0) return id;
            id = res.getIdentifier("ic_ime_switcher", "drawable", "android");
            if (id != 0) return id;
            id = res.getIdentifier("ic_lockscreen_ime", "drawable", "android");
            if (id != 0) return id;
        } catch (Throwable ignored) {
        }
        return 17301566; // android.R.drawable.ic_menu_edit
    }

    private String getCurrentImeLabel(Context context) {
        try {
            String curId = Settings.Secure.getString(context.getContentResolver(), "default_input_method");
            if (curId == null || curId.isEmpty()) {
                return null;
            }
            InputMethodManager imm = (InputMethodManager) context.getSystemService(Context.INPUT_METHOD_SERVICE);
            if (imm != null) {
                List<InputMethodInfo> list = imm.getInputMethodList();
                if (list != null) {
                    for (InputMethodInfo info : list) {
                        if (curId.equals(info.getId())) {
                            CharSequence label = info.loadLabel(context.getPackageManager());
                            if (label != null) {
                                return label.toString();
                            }
                        }
                    }
                }
            }
        } catch (Throwable ignored) {
        }
        return null;
    }
}
