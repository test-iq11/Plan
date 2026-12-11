package iq.school.khattati.plan;

import android.content.SharedPreferences;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "iq.school.khattati.plan/state";
    private static final String STATE = "khattati.plan.v1";
    private static final int MAX_STATE_SIZE = 65536;

    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        SharedPreferences preferences = getSharedPreferences("khattati", MODE_PRIVATE);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), CHANNEL)
            .setMethodCallHandler((call, result) -> {
                switch (call.method) {
                    case "read":
                        result.success(preferences.getString(STATE, null));
                        break;
                    case "write":
                        if (!(call.arguments instanceof String) || ((String) call.arguments).length() > MAX_STATE_SIZE) {
                            result.error("invalid_plan", "Invalid Khattati settings", null);
                            return;
                        }
                        preferences.edit().putString(STATE, (String) call.arguments).apply();
                        result.success(null);
                        break;
                    default:
                        result.notImplemented();
                }
            });
    }
}
