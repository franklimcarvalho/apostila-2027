package br.apostila2027;
import android.app.Activity;
import android.content.Context;
import android.os.Bundle;
import android.provider.Settings;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

public class MainActivity extends Activity {
    private WebView web;

    public class PrintBridge {
        @JavascriptInterface
        public void printPage() {
            runOnUiThread(() -> {
                PrintManager pm = (PrintManager) getSystemService(Context.PRINT_SERVICE);
                if (pm != null && web != null) {
                    PrintDocumentAdapter adapter = web.createPrintDocumentAdapter("APOSTILA 2027");
                    pm.print("APOSTILA 2027", adapter, new PrintAttributes.Builder().build());
                }
            });
        }
    }

    public class DeviceBridge {
        @JavascriptInterface
        public String getId() {
            try { return Settings.Secure.getString(getContentResolver(), Settings.Secure.ANDROID_ID); }
            catch (Exception e) { return ""; }
        }
    }

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        web = new WebView(this);
        setContentView(web);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(true);
        web.addJavascriptInterface(new PrintBridge(), "AndroidPrint");
        web.addJavascriptInterface(new DeviceBridge(), "AndroidDevice");
        web.setWebViewClient(new WebViewClient());
        // Sem WebChromeClient, alert/confirm/prompt do JavaScript nao aparecem no APK
        // (era a causa do "Apagar progresso nao funcionou" na v2.2).
        web.setWebChromeClient(new WebChromeClient());
        web.loadUrl("file:///android_asset/index.html");
    }

    @Override
    public void onBackPressed() {
        if (web != null && web.canGoBack()) web.goBack();
        else super.onBackPressed();
    }
}
