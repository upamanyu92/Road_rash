package io.github.upamanyu92.redlineriot;

import android.Manifest;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothClass;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothServerSocket;
import android.bluetooth.BluetoothSocket;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.graphics.Rect;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.LinkedBlockingQueue;

/**
 * Full-screen host for the game. The whole game is assets/index.html; this
 * class only gives it a WebView, keeps the screen on, hides the system bars,
 * maps the Back button onto pause / quit, and carries the multiplayer link
 * over Bluetooth (see Bt below).
 */
public class MainActivity extends Activity {
    private static final String GAME_URL = "file:///android_asset/index.html";

    /** Back: close the lobby, pause a running race, leave a paused race or the results, otherwise exit. */
    private static final String BACK_JS = "(function(){var g=window.__rr;if(!g||!g.scene)return 'exit';"
            + "var l=document.getElementById('lobby');if(l&&!l.classList.contains('hide')){if(g.net)g.mpClose();else g.hud.lobbyHide();return 'stay';}"
            + "if(g.mp){if(g.phase==='results')g.mpClose();else g.togglePause();return 'stay';}"
            + "if(g.phase==='race'||g.phase==='countdown'){if(g.paused){g.togglePause();g.toMenu();}else{g.togglePause();}return 'stay';}"
            + "if(g.phase==='results'||g.phase==='ending'){g.toMenu();return 'stay';}"
            + "return 'exit';})()";

    /** A shared race cannot be paused, so only single-player races stop when the app goes to the background. */
    private static final String SUSPEND_JS = "(function(){var g=window.__rr;if(!g)return;"
            + "if(!g.mp&&(g.phase==='race'||g.phase==='countdown')&&!g.paused)g.togglePause();"
            + "if(g.audio&&g.audio.ctx)g.audio.ctx.suspend();})()";

    private static final String RESUME_JS = "(function(){var g=window.__rr;"
            + "if(g&&g.audio&&g.audio.ctx&&g.audio.ctx.state==='suspended')g.audio.ctx.resume();})()";

    private static final int REQ_PERMISSIONS = 71, REQ_ENABLE = 72, REQ_DISCOVERABLE = 73;

    private WebView web;
    private Bt bt;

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
        s.setUserAgentString(s.getUserAgentString() + " RedlineRiotApp/1.3");

        web.setWebViewClient(new WebViewClient());
        web.setWebChromeClient(new WebChromeClient());
        // The page is our own bundled asset, so it is safe to hand it the Bluetooth bridge.
        bt = new Bt();
        web.addJavascriptInterface(bt, "RRNative");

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
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_PERMISSIONS && bt != null) {
            boolean ok = grantResults.length > 0;
            for (int r : grantResults) {
                ok &= r == PackageManager.PERMISSION_GRANTED;
            }
            bt.onPermissions(ok);
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_ENABLE && bt != null) {
            bt.onEnabled(resultCode == RESULT_OK);
        }
    }

    @Override
    protected void onDestroy() {
        if (bt != null) {
            bt.btClose();
        }
        if (web != null) {
            web.loadUrl("about:blank");
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }

    /**
     * Multiplayer link over classic Bluetooth (RFCOMM serial sockets).
     *
     * One phone hosts: it listens on a service record and accepts up to three
     * other phones. The others search, pick the host and connect. After that
     * both sides just exchange lines of text; the game page decides what the
     * lines mean. The page drives this object as window.RRNative and collects
     * what has arrived by calling btPoll() once a frame, so no call ever
     * crosses from a Bluetooth thread into the page.
     *
     * Slots: on the host, 1..3 are the joined phones. On a joined phone, 0 is
     * the host.
     */
    private final class Bt {
        private final UUID service = UUID.fromString("7d2f6a1c-52b6-4e0b-9a51-3f0c8e5d1a77");
        private final BluetoothAdapter adapter;
        private final ConcurrentLinkedQueue<String> events = new ConcurrentLinkedQueue<String>();
        private final Link[] links = new Link[4];
        private volatile BluetoothServerSocket server;
        private volatile boolean hosting;
        private volatile String pending;          // "host" or "scan", waiting on a permission or on Bluetooth being switched on
        private boolean receiverOn;

        private final BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                String action = intent.getAction();
                if (BluetoothDevice.ACTION_FOUND.equals(action)) {
                    BluetoothDevice d = intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
                    if (d != null && playable(d)) {
                        emit("device", -1, describe(d));
                    }
                } else if (BluetoothAdapter.ACTION_DISCOVERY_FINISHED.equals(action)) {
                    emit("state", -1, "scandone");
                }
            }
        };

        Bt() {
            BluetoothManager m = (BluetoothManager) getSystemService(Context.BLUETOOTH_SERVICE);
            adapter = m == null ? null : m.getAdapter();
        }

        private void emit(String kind, int peer, String text) {
            events.add(kind + "|" + peer + "|" + (text == null ? "" : text.replace('\n', ' ')));
        }

        // ------------------------------------------------- called by the page

        /** Everything that has happened since the last call, one event per line: kind|peer|text. */
        @JavascriptInterface
        public String btPoll() {
            if (events.isEmpty()) {
                return "";
            }
            StringBuilder sb = new StringBuilder();
            String e;
            int n = 0;
            while (n < 240 && (e = events.poll()) != null) {
                if (n++ > 0) {
                    sb.append('\n');
                }
                sb.append(e);
            }
            return sb.toString();
        }

        @JavascriptInterface
        public void btHost() {
            begin("host");
        }

        @JavascriptInterface
        public void btScan() {
            begin("scan");
        }

        @JavascriptInterface
        public void btConnect(final String address) {
            if (adapter == null) {
                emit("state", -1, "none");
                return;
            }
            new Thread(new Runnable() {
                @Override
                public void run() {
                    emit("state", -1, "connecting");
                    BluetoothSocket sock = null;
                    try {
                        adapter.cancelDiscovery();             // discovery starves a connection attempt
                        BluetoothDevice d = adapter.getRemoteDevice(address);
                        sock = d.createInsecureRfcommSocketToServiceRecord(service);
                        sock.connect();
                    } catch (Exception e) {
                        closeQuietly(sock);
                        emit("error", -1, "Could not join that phone. Is it hosting a race?");
                        return;
                    }
                    dropLinks();
                    attach(0, sock);
                }
            }, "rr-bt-connect").start();
        }

        /** Send one line to a slot, or to every slot when peer is negative. */
        @JavascriptInterface
        public void btSend(int peer, String line) {
            synchronized (links) {
                for (int i = 0; i < links.length; i++) {
                    if (links[i] != null && (peer < 0 || peer == i)) {
                        links[i].send(line);
                    }
                }
            }
        }

        @JavascriptInterface
        public void btClose() {
            pending = null;
            hosting = false;
            BluetoothServerSocket s = server;
            server = null;
            if (s != null) {
                try {
                    s.close();
                } catch (IOException ignored) {
                    // already closed
                }
            }
            dropLinks();
            try {
                if (adapter != null) {
                    adapter.cancelDiscovery();
                }
            } catch (Exception ignored) {
                // no permission or Bluetooth off: nothing to cancel
            }
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (receiverOn) {
                        receiverOn = false;
                        try {
                            unregisterReceiver(receiver);
                        } catch (Exception ignored) {
                            // was not registered
                        }
                    }
                }
            });
            events.clear();
        }

        // ------------------------------------------- permissions and power

        private void begin(String what) {
            pending = what;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    proceed();
                }
            });
        }

        private String[] missing(boolean scanning) {
            ArrayList<String> out = new ArrayList<String>();
            if (Build.VERSION.SDK_INT >= 31) {
                String[] all = {"android.permission.BLUETOOTH_CONNECT", "android.permission.BLUETOOTH_SCAN", "android.permission.BLUETOOTH_ADVERTISE"};
                for (String p : all) {
                    if (checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) {
                        out.add(p);
                    }
                }
            } else if (scanning && checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                out.add(Manifest.permission.ACCESS_FINE_LOCATION);   // Android 11 and older only report nearby devices with this
            }
            return out.toArray(new String[0]);
        }

        private void proceed() {
            String what = pending;
            if (what == null) {
                return;
            }
            if (adapter == null) {
                pending = null;
                emit("state", -1, "none");
                return;
            }
            String[] need = missing("scan".equals(what));
            if (need.length > 0) {
                requestPermissions(need, REQ_PERMISSIONS);
                return;
            }
            ready(what);
        }

        void onPermissions(boolean granted) {
            String what = pending;
            if (what == null) {
                return;
            }
            if (!granted && Build.VERSION.SDK_INT >= 31) {
                pending = null;
                emit("state", -1, "denied");
                return;
            }
            ready(what);        // on older Android a refusal only hides phones that were never paired
        }

        private void ready(String what) {
            try {
                if (!adapter.isEnabled()) {
                    startActivityForResult(new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), REQ_ENABLE);
                    return;
                }
            } catch (Exception e) {
                pending = null;
                emit("state", -1, "off");
                return;
            }
            pending = null;
            if ("host".equals(what)) {
                startHost();
            } else {
                startScan();
            }
        }

        void onEnabled(boolean on) {
            String what = pending;
            if (what == null) {
                return;
            }
            if (!on) {
                pending = null;
                emit("state", -1, "off");
                return;
            }
            ready(what);
        }

        // ------------------------------------------------------------ host

        private void startHost() {
            btCloseLinksAndServer();
            final BluetoothServerSocket s;
            try {
                s = adapter.listenUsingInsecureRfcommWithServiceRecord("RedlineRiot", service);
            } catch (Exception e) {
                emit("error", -1, "Could not open a Bluetooth race on this phone");
                return;
            }
            server = s;
            hosting = true;
            emit("state", -1, "hosting");
            try {
                // lets phones that have never paired with this one find it for five minutes
                Intent i = new Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE);
                i.putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 300);
                startActivityForResult(i, REQ_DISCOVERABLE);
            } catch (Exception ignored) {
                // paired phones can still join
            }
            new Thread(new Runnable() {
                @Override
                public void run() {
                    while (hosting && server == s) {
                        BluetoothSocket sock;
                        try {
                            sock = s.accept();
                        } catch (IOException e) {
                            break;
                        }
                        int slot = freeSlot();
                        if (slot < 0) {
                            closeQuietly(sock);
                        } else {
                            attach(slot, sock);
                        }
                    }
                }
            }, "rr-bt-accept").start();
        }

        private void btCloseLinksAndServer() {
            hosting = false;
            BluetoothServerSocket old = server;
            server = null;
            if (old != null) {
                try {
                    old.close();
                } catch (IOException ignored) {
                    // already closed
                }
            }
            dropLinks();
        }

        private int freeSlot() {
            synchronized (links) {
                for (int i = 1; i < links.length; i++) {
                    if (links[i] == null) {
                        return i;
                    }
                }
            }
            return -1;
        }

        // ------------------------------------------------------------ join

        private void startScan() {
            try {
                for (BluetoothDevice d : adapter.getBondedDevices()) {
                    if (playable(d)) {
                        emit("device", -1, describe(d));
                    }
                }
            } catch (Exception ignored) {
                // no paired phones to list
            }
            try {
                if (!receiverOn) {
                    IntentFilter f = new IntentFilter(BluetoothDevice.ACTION_FOUND);
                    f.addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED);
                    if (Build.VERSION.SDK_INT >= 33) {
                        registerReceiver(receiver, f, Context.RECEIVER_EXPORTED);
                    } else {
                        registerReceiver(receiver, f);
                    }
                    receiverOn = true;
                }
                if (adapter.isDiscovering()) {
                    adapter.cancelDiscovery();
                }
                emit("state", -1, adapter.startDiscovery() ? "scanning" : "scandone");
            } catch (Exception e) {
                emit("error", -1, "Could not search for nearby phones");
            }
        }

        /** Phones, tablets and laptops can run the game; headphones, watches and cars cannot. */
        private boolean playable(BluetoothDevice d) {
            try {
                BluetoothClass c = d.getBluetoothClass();
                if (c == null) {
                    return true;
                }
                int major = c.getMajorDeviceClass();
                return major == BluetoothClass.Device.Major.PHONE || major == BluetoothClass.Device.Major.COMPUTER
                        || major == BluetoothClass.Device.Major.UNCATEGORIZED || major == BluetoothClass.Device.Major.MISC;
            } catch (Exception e) {
                return true;
            }
        }

        private String describe(BluetoothDevice d) {
            String name = null;
            boolean paired = false;
            try {
                name = d.getName();
                paired = d.getBondState() == BluetoothDevice.BOND_BONDED;
            } catch (Exception ignored) {
                // name needs a permission we may not hold yet
            }
            if (name == null || name.isEmpty()) {
                name = d.getAddress();
            }
            return d.getAddress() + "|" + name.replace('|', ' ') + "|" + (paired ? "1" : "0");
        }

        // ----------------------------------------------------------- links

        private void attach(int slot, BluetoothSocket sock) {
            Link l = new Link(slot, sock);
            synchronized (links) {
                links[slot] = l;
            }
            String name = "";
            try {
                name = sock.getRemoteDevice().getName();
            } catch (Exception ignored) {
                // nameless is fine
            }
            emit("open", slot, name);
            l.start();
        }

        private void dropLinks() {
            Link[] copy;
            synchronized (links) {
                copy = links.clone();
            }
            for (Link l : copy) {
                if (l != null) {
                    l.drop(false);
                }
            }
        }

        private void closeQuietly(BluetoothSocket sock) {
            if (sock != null) {
                try {
                    sock.close();
                } catch (IOException ignored) {
                    // already closed
                }
            }
        }

        /** One open socket with a reader thread and a writer thread. */
        private final class Link {
            final int slot;
            final BluetoothSocket sock;
            final LinkedBlockingQueue<String> out = new LinkedBlockingQueue<String>(256);
            volatile boolean alive = true;

            Link(int slot, BluetoothSocket sock) {
                this.slot = slot;
                this.sock = sock;
            }

            void start() {
                new Thread(new Runnable() {
                    @Override
                    public void run() {
                        try {
                            BufferedReader r = new BufferedReader(new InputStreamReader(sock.getInputStream(), StandardCharsets.UTF_8));
                            String line;
                            while (alive && (line = r.readLine()) != null) {
                                if (!line.isEmpty()) {
                                    emit("msg", slot, line);
                                }
                            }
                        } catch (IOException ignored) {
                            // the other phone went away
                        }
                        drop(true);
                    }
                }, "rr-bt-read-" + slot).start();
                new Thread(new Runnable() {
                    @Override
                    public void run() {
                        try {
                            OutputStream o = sock.getOutputStream();
                            while (alive) {
                                String s = out.take();
                                if (!alive) {
                                    break;
                                }
                                o.write((s + "\n").getBytes(StandardCharsets.UTF_8));
                                if (out.isEmpty()) {
                                    o.flush();
                                }
                            }
                        } catch (IOException ignored) {
                            // the reader reports the loss
                        } catch (InterruptedException ignored) {
                            Thread.currentThread().interrupt();
                        }
                        drop(true);
                    }
                }, "rr-bt-write-" + slot).start();
            }

            void send(String line) {
                // Position updates are replaced by the next one anyway: skip them while the link is backed up
                // so the game never falls behind. Everything else (hits, start signals) must get through.
                boolean position = line.startsWith("[\"sn\"") || line.startsWith("[\"st\"");
                if (position && out.size() > 24) {
                    return;
                }
                if (!out.offer(line)) {
                    drop(true);          // hopelessly stalled
                }
            }

            void drop(boolean report) {
                synchronized (this) {
                    if (!alive) {
                        return;
                    }
                    alive = false;
                }
                closeQuietly(sock);
                synchronized (links) {
                    if (links[slot] == this) {
                        links[slot] = null;
                    }
                }
                out.clear();
                out.offer("");           // wakes the writer so it can exit
                if (report) {
                    emit("close", slot, "");
                }
            }
        }
    }
}
