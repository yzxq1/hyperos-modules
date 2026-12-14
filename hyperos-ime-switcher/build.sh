#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJ="$SCRIPT_DIR"
OUT_APK="${OUT_APK:-$SCRIPT_DIR/../hyperos-ime-switcher-v1.1.apk}"
TOOLS="${ANDROID_TOOLS_DIR:-$SCRIPT_DIR/build/tools}"
FW="${ANDROID_FW_DIR:-$SCRIPT_DIR/build/fw}"
BUILD="${BUILD_DIR:-$SCRIPT_DIR/build/tmp}"

rm -rf "$BUILD"
mkdir -p "$BUILD/stubs" "$BUILD/stub_classes" "$BUILD/app_classes" "$BUILD/dex" "$BUILD/res_compiled"

# 1. Create minimal compile-time stubs (not packaged into DEX)
mkdir -p "$BUILD/stubs/android/app" \
         "$BUILD/stubs/android/content/pm" \
         "$BUILD/stubs/android/content/res" \
         "$BUILD/stubs/android/os" \
         "$BUILD/stubs/android/provider" \
         "$BUILD/stubs/android/view/inputmethod" \
         "$BUILD/stubs/de/robv/android/xposed/callbacks"

cat > "$BUILD/stubs/android/app/Notification.java" << 'EOF'
package android.app;
import android.content.Context;
public class Notification {
    public static final int VISIBILITY_PUBLIC = 1;
    public static final String CATEGORY_SYSTEM = "sys";
    public static class Builder {
        public Builder(Context context, String channelId) {}
        public Builder setSmallIcon(int icon) { return this; }
        public Builder setContentTitle(CharSequence title) { return this; }
        public Builder setContentText(CharSequence text) { return this; }
        public Builder setOngoing(boolean ongoing) { return this; }
        public Builder setAutoCancel(boolean autoCancel) { return this; }
        public Builder setContentIntent(PendingIntent intent) { return this; }
        public Builder setVisibility(int visibility) { return this; }
        public Builder setCategory(String category) { return this; }
        public Notification build() { return null; }
    }
}
EOF

cat > "$BUILD/stubs/android/app/NotificationChannel.java" << 'EOF'
package android.app;
public class NotificationChannel {
    public NotificationChannel(String id, CharSequence name, int importance) {}
    public void setShowBadge(boolean showBadge) {}
}
EOF

cat > "$BUILD/stubs/android/app/NotificationManager.java" << 'EOF'
package android.app;
public class NotificationManager {
    public static final int IMPORTANCE_LOW = 2;
    public void createNotificationChannel(NotificationChannel channel) {}
    public void notify(int id, Notification notification) {}
    public void cancel(int id) {}
}
EOF

cat > "$BUILD/stubs/android/app/PendingIntent.java" << 'EOF'
package android.app;
import android.content.Context;
import android.content.Intent;
public class PendingIntent {
    public static final int FLAG_UPDATE_CURRENT = 134217728;
    public static final int FLAG_IMMUTABLE = 67108864;
    public static PendingIntent getBroadcast(Context context, int requestCode, Intent intent, int flags) { return null; }
}
EOF

cat > "$BUILD/stubs/android/content/BroadcastReceiver.java" << 'EOF'
package android.content;
public abstract class BroadcastReceiver {
    public abstract void onReceive(Context context, Intent intent);
}
EOF

cat > "$BUILD/stubs/android/content/ContentResolver.java" << 'EOF'
package android.content;
public class ContentResolver {}
EOF

cat > "$BUILD/stubs/android/content/Context.java" << 'EOF'
package android.content;
import android.content.pm.PackageManager;
import android.content.res.Resources;
public abstract class Context {
    public static final String NOTIFICATION_SERVICE = "notification";
    public static final String INPUT_METHOD_SERVICE = "input_method";
    public abstract Object getSystemService(String name);
    public abstract Intent registerReceiver(BroadcastReceiver receiver, IntentFilter filter);
    public abstract Intent registerReceiver(BroadcastReceiver receiver, IntentFilter filter, int flags);
    public abstract Resources getResources();
    public abstract ContentResolver getContentResolver();
    public abstract PackageManager getPackageManager();
}
EOF

cat > "$BUILD/stubs/android/content/Intent.java" << 'EOF'
package android.content;
public class Intent {
    public Intent(String action) {}
    public Intent setPackage(String packageName) { return this; }
}
EOF

cat > "$BUILD/stubs/android/content/IntentFilter.java" << 'EOF'
package android.content;
public class IntentFilter {
    public IntentFilter(String action) {}
}
EOF

cat > "$BUILD/stubs/android/content/pm/PackageManager.java" << 'EOF'
package android.content.pm;
public abstract class PackageManager {}
EOF

cat > "$BUILD/stubs/android/content/res/Resources.java" << 'EOF'
package android.content.res;
public class Resources {
    public int getIdentifier(String name, String defType, String defPackage) { return 0; }
}
EOF

cat > "$BUILD/stubs/android/os/Binder.java" << 'EOF'
package android.os;
public class Binder {
    public static long clearCallingIdentity() { return 0; }
    public static void restoreCallingIdentity(long token) {}
}
EOF

cat > "$BUILD/stubs/android/os/Handler.java" << 'EOF'
package android.os;
public class Handler {
    public boolean post(Runnable r) { return false; }
}
EOF

cat > "$BUILD/stubs/android/os/UserHandle.java" << 'EOF'
package android.os;
public final class UserHandle {}
EOF

cat > "$BUILD/stubs/android/provider/Settings.java" << 'EOF'
package android.provider;
import android.content.ContentResolver;
public final class Settings {
    public static final class Secure {
        public static String getString(ContentResolver resolver, String name) { return null; }
    }
}
EOF

cat > "$BUILD/stubs/android/view/inputmethod/InputMethodInfo.java" << 'EOF'
package android.view.inputmethod;
import android.content.pm.PackageManager;
public final class InputMethodInfo {
    public String getId() { return null; }
    public CharSequence loadLabel(PackageManager pm) { return null; }
}
EOF

cat > "$BUILD/stubs/android/view/inputmethod/InputMethodManager.java" << 'EOF'
package android.view.inputmethod;
import java.util.List;
public final class InputMethodManager {
    public List<InputMethodInfo> getInputMethodList() { return null; }
}
EOF

cat > "$BUILD/stubs/de/robv/android/xposed/IXposedHookLoadPackage.java" << 'EOF'
package de.robv.android.xposed;
import de.robv.android.xposed.callbacks.XC_LoadPackage;
public interface IXposedHookLoadPackage {
    void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) throws Throwable;
}
EOF

cat > "$BUILD/stubs/de/robv/android/xposed/XC_MethodHook.java" << 'EOF'
package de.robv.android.xposed;
public abstract class XC_MethodHook {
    public static class MethodHookParam {
        public Object thisObject;
        public Object[] args;
    }
    public class Unhook {}
    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {}
    protected void afterHookedMethod(MethodHookParam param) throws Throwable {}
}
EOF

cat > "$BUILD/stubs/de/robv/android/xposed/XposedBridge.java" << 'EOF'
package de.robv.android.xposed;
public final class XposedBridge {
    public static void log(String text) {}
    public static void log(Throwable t) {}
}
EOF

cat > "$BUILD/stubs/de/robv/android/xposed/XposedHelpers.java" << 'EOF'
package de.robv.android.xposed;
public final class XposedHelpers {
    public static Class<?> findClass(String className, ClassLoader classLoader) { return null; }
    public static XC_MethodHook.Unhook findAndHookMethod(Class<?> clazz, String methodName, Object... parameterTypesAndCallback) { return null; }
    public static Object getObjectField(Object obj, String fieldName) { return null; }
    public static Object callMethod(Object obj, String methodName, Object... args) { return null; }
}
EOF

cat > "$BUILD/stubs/de/robv/android/xposed/callbacks/XC_LoadPackage.java" << 'EOF'
package de.robv.android.xposed.callbacks;
public class XC_LoadPackage {
    public static class LoadPackageParam {
        public String packageName;
        public String processName;
        public ClassLoader classLoader;
    }
}
EOF

# 2. Compile stubs
find "$BUILD/stubs" -name "*.java" > "$BUILD/stubs.list"
javac --release 11 -d "$BUILD/stub_classes" @"$BUILD/stubs.list"

# 3. Compile module source against stubs
javac --release 11 -cp "$BUILD/stub_classes" -d "$BUILD/app_classes" \
    "$PROJ/src/com/antigravity/hyperos/imeswitcher/ImeSwitcherHook.java"

# 4. Convert app_classes to classes.dex using D8
find "$BUILD/app_classes" -name "*.class" > "$BUILD/classes.list"
java -cp "$TOOLS/r8.jar" com.android.tools.r8.D8 \
    --min-api 31 \
    --output "$BUILD/dex" \
    $(cat "$BUILD/classes.list")

# 5. Compile resources & link base APK using aapt2
"$TOOLS/aapt2" compile --dir "$PROJ/res" -o "$BUILD/res_compiled/res.zip"
"$TOOLS/aapt2" link \
    -o "$BUILD/unsigned.apk" \
    -I "$FW/framework-res.apk" \
    --manifest "$PROJ/AndroidManifest.xml" \
    -A "$PROJ/assets" \
    "$BUILD/res_compiled/res.zip"

# 6. Add classes.dex into unsigned.apk
(cd "$BUILD/dex" && zip -u "$BUILD/unsigned.apk" classes.dex)

# 7. Generate keystore if needed and sign with apksig (v1 + v2 + v3)
KEYSTORE="$TOOLS/debug.jks"
if [ ! -f "$KEYSTORE" ]; then
    keytool -genkeypair -v \
        -keystore "$KEYSTORE" \
        -storepass android \
        -keypass android \
        -alias antigravity \
        -keyalg RSA -keysize 2048 -validity 10000 \
        -dname "CN=Antigravity, OU=HyperOS, O=Local, L=CN, ST=CN, C=CN"
fi

# Compile a 25-line ApkSigner runner using apksigner.jar
cat > "$BUILD/SignApk.java" << 'EOF'
import com.android.apksig.ApkSigner;
import java.io.File;
import java.io.FileInputStream;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.Collections;
public class SignApk {
    public static void main(String[] args) throws Exception {
        KeyStore ks = KeyStore.getInstance("JKS");
        try (FileInputStream fis = new FileInputStream(args[0])) {
            ks.load(fis, "android".toCharArray());
        }
        PrivateKey key = (PrivateKey) ks.getKey("antigravity", "android".toCharArray());
        X509Certificate cert = (X509Certificate) ks.getCertificate("antigravity");
        ApkSigner.SignerConfig cfg = new ApkSigner.SignerConfig.Builder("antigravity", key, Collections.singletonList(cert)).build();
        new ApkSigner.Builder(Collections.singletonList(cfg))
                .setInputApk(new File(args[1]))
                .setOutputApk(new File(args[2]))
                .setV1SigningEnabled(true)
                .setV2SigningEnabled(true)
                .setV3SigningEnabled(true)
                .build()
                .sign();
        System.out.println("Signed successfully: " + args[2]);
    }
}
EOF

javac --release 11 -cp "$TOOLS/apksigner.jar" -d "$BUILD" "$BUILD/SignApk.java"
java -cp "$BUILD:$TOOLS/apksigner.jar" SignApk "$KEYSTORE" "$BUILD/unsigned.apk" "$OUT_APK"
ls -lh "$OUT_APK"
