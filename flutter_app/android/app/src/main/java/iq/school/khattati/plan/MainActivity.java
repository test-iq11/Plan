package iq.school.khattati.plan;

import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.provider.DocumentsContract;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "iq.school.khattati.plan/state";
    private static final String STATE = "khattati.plan.v1";
    private static final int MAX_STATE_SIZE = 65536;
    private static final int CREATE_PDF = 26317;
    private static final ExecutorService FILE_WORK = Executors.newSingleThreadExecutor();
    private PendingPdf pendingPdf;

    private static final class PendingPdf {
        final byte[] data;
        final MethodChannel.Result reply;

        PendingPdf(byte[] data, MethodChannel.Result reply) {
            this.data = data;
            this.reply = reply;
        }
    }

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

        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "iq.school.khattati.plan/documents")
            .setMethodCallHandler(this::handleDocument);
    }

    private void handleDocument(MethodCall call, MethodChannel.Result result) {
        switch (call.method) {
            case "encodePage":
                if (!(call.arguments instanceof byte[])) {
                    result.error("invalid_image", "Page image expected", null);
                    return;
                }
                byte[] png = (byte[]) call.arguments;
                FILE_WORK.execute(() -> encodePage(png, result));
                break;
            case "savePdf":
                Object bytes = call.argument("bytes");
                Object name = call.argument("name");
                if (!(bytes instanceof byte[]) || !(name instanceof String) || pendingPdf != null) {
                    result.error("invalid_document", "Cannot open document picker", null);
                    return;
                }
                pendingPdf = new PendingPdf((byte[]) bytes, result);
                try {
                    Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/pdf")
                        .putExtra(Intent.EXTRA_TITLE, (String) name);
                    startActivityForResult(intent, CREATE_PDF);
                } catch (RuntimeException error) {
                    pendingPdf = null;
                    result.error("save_failed", error.getMessage(), null);
                }
                break;
            default:
                result.notImplemented();
        }
    }

    private void encodePage(byte[] png, MethodChannel.Result result) {
        Bitmap bitmap = null;
        try {
            bitmap = BitmapFactory.decodeByteArray(png, 0, png.length);
            if (bitmap == null) {
                throw new IOException("Could not read the page");
            }
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 95, output)) {
                throw new IOException("Could not encode the page");
            }
            byte[] jpeg = output.toByteArray();
            runOnUiThread(() -> result.success(jpeg));
        } catch (RuntimeException | IOException error) {
            runOnUiThread(() -> result.error("image_failed", error.getMessage(), null));
        } finally {
            if (bitmap != null) {
                bitmap.recycle();
            }
        }
    }

    @Override
    public void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != CREATE_PDF || pendingPdf == null) {
            return;
        }
        PendingPdf request = pendingPdf;
        pendingPdf = null;
        Uri uri = data == null ? null : data.getData();
        if (resultCode != RESULT_OK || uri == null) {
            request.reply.success(false);
            return;
        }
        FILE_WORK.execute(() -> writePdf(uri, request));
    }

    private void writePdf(Uri uri, PendingPdf request) {
        try (OutputStream stream = getContentResolver().openOutputStream(uri, "w")) {
            if (stream == null) {
                throw new IOException("Could not open the destination");
            }
            stream.write(request.data);
        } catch (RuntimeException | IOException error) {
            try {
                DocumentsContract.deleteDocument(getContentResolver(), uri);
            } catch (Exception ignored) {
                // Some storage providers do not support deleting the newly created destination.
            }
            runOnUiThread(() -> request.reply.error("save_failed", error.getMessage(), null));
            return;
        }
        runOnUiThread(() -> request.reply.success(true));
    }
}
