package iq.school.khattati.plan;

import android.app.Activity;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.graphics.Color;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.CancellationSignal;
import android.os.Handler;
import android.os.ParcelFileDescriptor;
import android.print.PageRange;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintManager;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import org.json.JSONException;
import org.json.JSONTokener;
import android.widget.FrameLayout;
import android.widget.Toast;
import android.window.OnBackInvokedDispatcher;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Collections;

public final class MainActivity extends Activity {
    private static final String PAGE_URL = "file:///android_asset/index.html";
    private static final String OLD_ORIGIN = "https://appassets.androidplatform.net/index.html";
    private static final String PLAN_STATE = "khattati.plan.v1";
    private static final String MIGRATION_COMPLETE = "migrated_220";
    private static final String PAGE_ASSET = "index.html";
    private static final int MAX_PRINT_MARKUP = 250_000;
    private static final int MAX_STATE_SIZE = 65_536;

    private SharedPreferences preferences;
    private boolean migrating;
    private WebView page;
    private WebView printPage;
    private String printStyles;

    @Override
    public void onCreate(Bundle savedState) {
        super.onCreate(savedState);

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.WHITE);
        fitSystemBars(root);
        preferences = getSharedPreferences("khattati", MODE_PRIVATE);
        if ((getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            WebView.setWebContentsDebuggingEnabled(true);
        }
        page = createWebView();
        page.getSettings().setDomStorageEnabled(true);
        page.setWebViewClient(new LocalPageClient());
        page.addJavascriptInterface(new PrintBridge(), "KhattatiPrint");
        page.addJavascriptInterface(new PlanStorage(), "KhattatiStorage");
        root.addView(page, new FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT
        ));
        setContentView(root);

        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::goBack
            );
        }
        if (savedState == null || !preferences.getBoolean(MIGRATION_COMPLETE, false)
            || page.restoreState(savedState) == null) {
            loadPlan();
        }
    }

    private void loadPlan() {
        if (preferences.getBoolean(MIGRATION_COMPLETE, false)) {
            page.loadUrl(PAGE_URL);
            return;
        }
        // Version 2.2.0 stored settings at this HTTPS origin. The migration page itself is local.
        migrating = true;
        page.setWebViewClient(new LocalPageClient() {
            @Override
            public void onPageFinished(WebView view, String url) {
                if (migrating && OLD_ORIGIN.equals(url)) {
                    view.evaluateJavascript(
                        "try { localStorage.getItem('khattati.plan.v1'); } catch (error) { null; }",
                        encoded -> {
                            Object oldState = null;
                            if (encoded != null) {
                                try {
                                    oldState = new JSONTokener(encoded).nextValue();
                                } catch (JSONException ignored) {
                                }
                            }
                            finishMigration(oldState instanceof String ? (String) oldState : null);
                        }
                    );
                }
            }
        });
        page.loadDataWithBaseURL(OLD_ORIGIN,
            "<!doctype html><meta charset='utf-8'><p dir='rtl'>جارٍ فتح خطتي…</p>",
            "text/html", "UTF-8", OLD_ORIGIN);
        new Handler(getMainLooper()).postDelayed(() -> finishMigration(null), 1800);
    }

    private void finishMigration(String oldState) {
        if (!migrating || page == null || isDestroyed()) {
            return;
        }
        migrating = false;
        SharedPreferences.Editor editor = preferences.edit().putBoolean(MIGRATION_COMPLETE, true);
        if (oldState != null && oldState.length() <= MAX_STATE_SIZE && !preferences.contains(PLAN_STATE)) {
            editor.putString(PLAN_STATE, oldState);
        }
        editor.apply();
        page.setWebViewClient(new LocalPageClient() {
            @Override
            public void onPageFinished(WebView view, String url) {
                if (isLocalPage(Uri.parse(url))) {
                    view.clearHistory();
                    view.setWebViewClient(new LocalPageClient());
                }
            }
        });
        page.loadUrl(PAGE_URL);
    }

    private void fitSystemBars(FrameLayout root) {
        Window window = getWindow();
        if (Build.VERSION.SDK_INT < 30) {
            return;
        }
        window.setDecorFitsSystemWindows(false);
        WindowInsetsController controller = window.getInsetsController();
        if (controller != null) {
            int appearance = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            controller.setSystemBarsAppearance(appearance, appearance);
        }
        root.setOnApplyWindowInsetsListener((view, windowInsets) -> {
            Insets insets = windowInsets.getInsets(
                WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout()
                    | WindowInsets.Type.ime()
            );
            view.setPadding(insets.left, insets.top, insets.right, insets.bottom);
            return WindowInsets.CONSUMED;
        });
    }

    private WebView createWebView() {
        WebView webView = new WebView(this);
        webView.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        webView.setBackgroundColor(Color.WHITE);
        webView.setWebChromeClient(new WebChromeClient());
        WebSettings settings = webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setDefaultTextEncodingName("UTF-8");
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        return webView;
    }

    private static boolean isLocalPage(Uri uri) {
        String authority = uri.getAuthority();
        return "file".equals(uri.getScheme()) && (authority == null || authority.isEmpty())
            && "/android_asset/index.html".equals(uri.getPath());
    }

    private static class LocalPageClient extends WebViewClient {
        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            return !isLocalPage(request.getUrl());
        }

        @Override
        public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
            Uri url = request.getUrl();
            if (isLocalPage(url) || (!request.isForMainFrame() && "data".equals(url.getScheme()))) {
                return null;
            }
            return new WebResourceResponse(
                "text/plain", "UTF-8", 404, "Not found", Collections.emptyMap(), null
            );
        }
    }

    private final class PlanStorage {
        @JavascriptInterface
        public String read() {
            return preferences.getString(PLAN_STATE, null);
        }

        @JavascriptInterface
        public void write(String data) {
            if (data != null && data.length() <= MAX_STATE_SIZE) {
                preferences.edit().putString(PLAN_STATE, data).apply();
            }
        }
    }

    private final class PrintBridge {
        @JavascriptInterface
        public void printPlan(String title, String markup) {
            if (markup == null || markup.isEmpty() || markup.length() > MAX_PRINT_MARKUP) {
                runOnUiThread(() -> notifyUser(R.string.print_unavailable));
                return;
            }
            runOnUiThread(() -> preparePrint(title, markup));
        }
    }

    private void preparePrint(String title, String markup) {
        if (isFinishing() || isDestroyed() || printPage != null) {
            return;
        }
        final String styles;
        try {
            styles = getPrintStyles();
        } catch (IOException error) {
            notifyUser(R.string.print_unavailable);
            return;
        }
        final String documentName = title == null || title.trim().isEmpty()
            ? getString(R.string.app_name) : title;

        WebView printing = createWebView();
        printPage = printing;
        printing.setWebViewClient(new LocalPageClient() {
            private boolean ready;

            @Override
            public void onPageFinished(WebView view, String url) {
                if (!ready && printPage == view) {
                    ready = true;
                    waitForFonts(view, documentName, 12);
                }
            }
        });
        String document = "<!doctype html><html lang=\"ar-IQ\" dir=\"rtl\">"
            + "<head><meta charset=\"utf-8\"><style>" + styles + "</style></head>"
            + "<body>" + markup + "</body></html>";
        printing.loadDataWithBaseURL(PAGE_URL, document, "text/html", "UTF-8", null);
    }

    private String getPrintStyles() throws IOException {
        if (printStyles == null) {
            try (InputStream input = getAssets().open(PAGE_ASSET);
                 ByteArrayOutputStream bytes = new ByteArrayOutputStream()) {
                byte[] buffer = new byte[8192];
                int received;
                while ((received = input.read(buffer)) != -1) {
                    bytes.write(buffer, 0, received);
                }
                String source = new String(bytes.toByteArray(), StandardCharsets.UTF_8);
                int start = source.indexOf("<style>");
                int end = source.indexOf("</style>", start);
                if (start < 0 || end <= start) {
                    throw new IOException("Missing page styles");
                }
                printStyles = source.substring(start + "<style>".length(), end);
            }
        }
        return printStyles;
    }

    private void waitForFonts(WebView view, String title, int attempts) {
        if (printPage != view || isFinishing() || isDestroyed()) {
            return;
        }
        view.evaluateJavascript("!document.fonts || document.fonts.status === 'loaded'", ready -> {
            if (printPage != view || isFinishing() || isDestroyed()) {
                return;
            }
            if ("true".equals(ready) || attempts == 0) {
                startPrint(view, title);
            } else {
                new Handler(getMainLooper()).postDelayed(
                    () -> waitForFonts(view, title, attempts - 1), 100
                );
            }
        });
    }

    private void startPrint(WebView view, String title) {
        PrintManager manager = getSystemService(PrintManager.class);
        if (manager == null) {
            releasePrintPage(view);
            notifyUser(R.string.print_unavailable);
            return;
        }
        PrintDocumentAdapter delegate = view.createPrintDocumentAdapter(title);
        PrintDocumentAdapter job = new PrintDocumentAdapter() {
            @Override
            public void onStart() {
                delegate.onStart();
            }

            @Override
            public void onLayout(PrintAttributes oldAttributes, PrintAttributes newAttributes,
                                 CancellationSignal signal, LayoutResultCallback callback,
                                 Bundle metadata) {
                delegate.onLayout(oldAttributes, newAttributes, signal, callback, metadata);
            }

            @Override
            public void onWrite(PageRange[] pages, ParcelFileDescriptor destination,
                                CancellationSignal signal, WriteResultCallback callback) {
                delegate.onWrite(pages, destination, signal, callback);
            }

            @Override
            public void onFinish() {
                try {
                    delegate.onFinish();
                } finally {
                    releasePrintPage(view);
                }
            }
        };
        PrintAttributes attributes = new PrintAttributes.Builder()
            .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
            .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
            .build();
        try {
            manager.print(title, job, attributes);
        } catch (IllegalStateException | SecurityException error) {
            releasePrintPage(view);
            notifyUser(R.string.print_unavailable);
        }
    }

    private void notifyUser(int message) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
    }

    private void releasePrintPage(WebView view) {
        if (view != null && printPage == view) {
            printPage = null;
            view.destroy();
        }
    }

    private void goBack() {
        if (page != null && page.canGoBack()) {
            page.goBack();
        } else {
            finish();
        }
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        goBack();
    }

    @Override
    protected void onSaveInstanceState(Bundle state) {
        if (page != null && !migrating) {
            page.saveState(state);
        }
        super.onSaveInstanceState(state);
    }

    @Override
    protected void onDestroy() {
        releasePrintPage(printPage);
        if (page != null) {
            page.removeJavascriptInterface("KhattatiPrint");
            page.removeJavascriptInterface("KhattatiStorage");
            if (page.getParent() instanceof FrameLayout) {
                ((FrameLayout) page.getParent()).removeView(page);
            }
            page.destroy();
            page = null;
        }
        super.onDestroy();
    }
}
