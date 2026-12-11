package iq.school.khattati.plan;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.CancellationSignal;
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
import android.widget.FrameLayout;
import android.widget.Toast;
import android.window.OnBackInvokedDispatcher;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Collections;

public final class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final String PAGE_URL = "https://" + HOST + "/index.html";
    private static final String PAGE_ASSET = "index.html";
    private static final int MAX_PRINT_MARKUP = 250_000;

    private WebView page;
    private WebView printPage;
    private String printStyles;

    @Override
    public void onCreate(Bundle savedState) {
        super.onCreate(savedState);

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.WHITE);
        fitSystemBars(root);
        page = createWebView();
        page.getSettings().setDomStorageEnabled(true);
        page.setWebViewClient(new LocalPageClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                if (!isLocalPage(request.getUrl())) {
                    return super.shouldInterceptRequest(view, request);
                }
                try {
                    WebResourceResponse response = new WebResourceResponse(
                        "text/html", "UTF-8", getAssets().open(PAGE_ASSET)
                    );
                    response.setResponseHeaders(Collections.singletonMap("Cache-Control", "no-store"));
                    return response;
                } catch (IOException error) {
                    runOnUiThread(() -> notifyUser(R.string.page_unavailable));
                    return blocked();
                }
            }
        });
        page.addJavascriptInterface(new PrintBridge(), "KhattatiPrint");
        root.addView(page, new FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT
        ));
        setContentView(root);

        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::goBack
            );
        }
        if (savedState == null || page.restoreState(savedState) == null) {
            page.loadUrl(PAGE_URL);
        }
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
        return "https".equals(uri.getScheme()) && HOST.equals(uri.getHost())
            && ("/index.html".equals(uri.getPath()) || "/".equals(uri.getPath()));
    }

    private static WebResourceResponse blocked() {
        return new WebResourceResponse(
            "text/plain", "UTF-8", 404, "Not found", Collections.emptyMap(), null
        );
    }

    private static class LocalPageClient extends WebViewClient {
        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            return !isLocalPage(request.getUrl());
        }

        @Override
        public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
            return blocked();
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
                new android.os.Handler(getMainLooper()).postDelayed(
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
        if (page != null) {
            page.saveState(state);
        }
        super.onSaveInstanceState(state);
    }

    @Override
    protected void onDestroy() {
        releasePrintPage(printPage);
        if (page != null) {
            page.removeJavascriptInterface("KhattatiPrint");
            if (page.getParent() instanceof FrameLayout) {
                ((FrameLayout) page.getParent()).removeView(page);
            }
            page.destroy();
            page = null;
        }
        super.onDestroy();
    }
}
