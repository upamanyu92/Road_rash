package io.github.upamanyu92.redlineriot;

import android.app.Activity;
import android.graphics.Rect;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowManager;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.util.ArrayList;

/**
 * Full-screen host for the game. The whole game is assets/index.html; this
 * class only gives it a WebView, keeps the screen on, hides the system bars
 * and maps the Back button onto pause / quit.
 */
public class MainActivity extends Activity {
    private static final String GAME_URL = "file:///android_asset/index.html";

    /** Back: pause a running race, leave a paused race or the results, otherwise exit. */
    private static final String BACK_JS = "(function(){var g=window.__rr;if(!g||!g.scene)return 'exit';"
            + "if(g.phase==='race'||g.phase==='countdown'){if(g.paused){g.togglePause();g.toMenu();}else{g.togglePause();}return 'stay';}"
            + "if(g.phase==='results'||g.phase==='ending'){g.toMenu();return 'stay';}"
            + "return 'exit';})()";

    private static final String SUSPEND_JS = "(function(){var g=window.__rr;if(!g)return;"
            + "if((g.phase==='race'||g.phase==='countdown')&&!g.paused)g.togglePause();"
            + "if(g.audio&&g.audio.ctx)g.audio.ctx.suspend();})()";

    private static final String RESUME_JS = "(function(){var g=window.__rr;"
            + "if(g&&g.audio&&g.audio.ctx&&g.audio.ctx.state==='suspended')g.audio.ctx.resume();})()";

    private WebView web;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);

        web = new WebView(this);
        web.setBackgroundColor(0xFF08080A);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.setHapticFeedbackEnabled(false);
        // Held steering buttons must not turn into long-press text selection.
        web.setOnLongClickListener(new View.OnLongClickListener() {
            @Override
            public boolean onLongClick(View v) {
                return true;
            }
        });

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);                 // save game lives in localStorage
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);                  // bundled assets stay readable; nothing else on disk is
        s.setAllowContentAccess(false);
        s.setSupportZoom(false);
        s.setBuiltInZoomControls(false);
        s.setDisplayZoomControls(false);
        s.setTextZoom(100);                           // ignore the system font-size setting
        s.setUserAgentString(s.getUserAgentString() + " RedlineRiotApp/1.1");

        web.setWebViewClient(new WebViewClient());
        web.setWebChromeClient(new WebChromeClient());

        // Keep the system back/home edge swipes away from the on-screen controls.
        if (Build.VERSION.SDK_INT >= 29) {
            web.addOnLayoutChangeListener(new View.OnLayoutChangeListener() {
                @Override
                public void onLayoutChange(View v, int left, int top, int right, int bottom,
                                           int oldLeft, int oldTop, int oldRight, int oldBottom) {
                    float dp = v.getResources().getDisplayMetrics().density;
                    int w = right - left, h = bottom - top, edge = (int) (48 * dp), tall = (int) (200 * dp);
                    ArrayList<Rect> rects = new ArrayList<Rect>();
                    rects.add(new Rect(0, Math.max(0, h - tall), edge, h));
                    rects.add(new Rect(Math.max(0, w - edge), Math.max(0, h - tall), w, h));
                    v.setSystemGestureExclusionRects(rects);
                }
            });
        }

        setContentView(web);
        web.loadUrl(GAME_URL);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) {
            hideSystemBars();
        }
    }

    @SuppressWarnings("deprecation")
    private void hideSystemBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
    }

    @Override
    protected void onResume() {
        super.onResume();
        web.onResume();
        hideSystemBars();
        web.evaluateJavascript(RESUME_JS, null);
    }

    @Override
    protected void onPause() {
        // Pause the race and silence the synthesiser before the page goes to the background.
        web.evaluateJavascript(SUSPEND_JS, null);
        web.onPause();
        super.onPause();
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        web.evaluateJavascript(BACK_JS, new ValueCallback<String>() {
            @Override
            public void onReceiveValue(String value) {
                if (value == null || !value.contains("stay")) {
                    finish();
                }
            }
        });
    }

    @Override
    protected void onDestroy() {
        if (web != null) {
            web.loadUrl("about:blank");
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }
}
