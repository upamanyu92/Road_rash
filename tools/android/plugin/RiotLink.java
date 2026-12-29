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
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.graphics.Rect;
import android.os.Build;
import android.os.PowerManager;
import android.view.View;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.LinkedBlockingQueue;

/**
 * The bits of Android the game needs and Godot does not offer: multiplayer over classic Bluetooth (RFCOMM serial
 * sockets), the phone's thermal state for the performance test, and keeping edge swipes off the steering buttons.
 *
 * Bluetooth: one phone hosts, listening on a service record, and accepts up to three others. The others search, pick the
 * host and connect. After that both sides just exchange lines of text; net/session.gd decides what the lines mean. The
 * game collects what has arrived by calling btPoll() once a frame, so no call ever crosses from a Bluetooth thread into it.
 * Slots: on the host, 1..3 are the joined phones. On a joined phone, 0 is the host.
 *
 * The service UUID and the protocol are the same as in the 1.x app.
 */
public class RiotLink extends GodotPlugin {
    private static final int REQ_PERMISSIONS = 7101, REQ_ENABLE = 7102, REQ_DISCOVERABLE = 7103;

    public RiotLink(Godot godot) {
        super(godot);
        BluetoothManager m = (BluetoothManager) getContext().getSystemService(Context.BLUETOOTH_SERVICE);
        adapter = m == null ? null : m.getAdapter();
    }

    /** The game turns with the phone even when the system's rotation lock is on, as the 1.x app did. */
    @Override
    public View onMainCreate(Activity activity) {
        activity.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR);
        return super.onMainCreate(activity);
    }

    @Override
    public String getPluginName() {
        return "RiotLink";
    }

    @UsedByGodot
    public boolean btAvailable() {
        return adapter != null;
    }

    /**
     * Copies the browser storage of the 1.x app, a WebView, to where the game may read it: Godot's file functions stop at the
     * app's own files and cache folders. Returns the folder with the copy, or "" when there was nothing to copy.
     */
    @UsedByGodot
    public String oldSave() {
        String[] places = {"app_webview/Default/Local Storage/leveldb", "app_webview/Local Storage/leveldb"};
        for (String place : places) {
            File[] files = new File(getContext().getDataDir(), place).listFiles();
            if (files == null) {
                continue;
            }
            File to = new File(getContext().getCacheDir(), "save-1x");
            to.mkdirs();
            int copied = 0;
            for (File f : files) {
                String n = f.getName();
                if (!n.endsWith(".log") && !n.endsWith(".ldb") && !n.endsWith(".sst")) {
                    continue;
                }
                try (InputStream in = new FileInputStream(f); OutputStream out = new FileOutputStream(new File(to, n))) {
                    byte[] buf = new byte[16384];
                    for (int k = in.read(buf); k > 0; k = in.read(buf)) {
                        out.write(buf, 0, k);
                    }
                    copied++;
                } catch (IOException ignored) {
                    // one unreadable file: the others may still hold the save
                }
            }
            if (copied > 0) {
                return to.getAbsolutePath();
            }
        }
        return "";
    }

    /** "thermal status|headroom|battery tenths of a degree|battery percent"; -1 where the phone does not say. */
    @UsedByGodot
    public String heat() {
        int status = -1, temp = -1, level = -1;
        float room = -1f;
        Context c = getContext();
        try {
            PowerManager pm = (PowerManager) c.getSystemService(Context.POWER_SERVICE);
            if (Build.VERSION.SDK_INT >= 29) {
                status = pm.getCurrentThermalStatus();
            }
            if (Build.VERSION.SDK_INT >= 30) {
                room = pm.getThermalHeadroom(10);
            }
            Intent i = c.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            if (i != null) {
                temp = i.getIntExtra("temperature", -1);
                level = i.getIntExtra("level", -1);
            }
        } catch (Exception ignored) {
            // report what we have
        }
        return status + "|" + (Float.isNaN(room) ? -1f : room) + "|" + temp + "|" + level;
    }

    /** Leaves the game the way Android wants launcher apps to: into the background, ready to come straight back. */
    @UsedByGodot
    public void toBackground() {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                Activity a = getActivity();
                if (a != null) {
                    a.moveTaskToBack(true);
                }
            }
        });
    }

    /** Keeps the system back and home edge swipes away from the on-screen controls in the lower corners. */
    @UsedByGodot
    public void guardEdges(final boolean on) {
        if (Build.VERSION.SDK_INT < 29) {
            return;
        }
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                Activity a = getActivity();
                if (a == null) {
                    return;
                }
                View v = a.getWindow().getDecorView();
                float dp = v.getResources().getDisplayMetrics().density;
                int w = v.getWidth(), h = v.getHeight(), edge = (int) (48 * dp), tall = (int) (200 * dp);
                ArrayList<Rect> rects = new ArrayList<Rect>();
                if (on) {
                    rects.add(new Rect(0, Math.max(0, h - tall), edge, h));
                    rects.add(new Rect(Math.max(0, w - edge), Math.max(0, h - tall), w, h));
                }
                v.setSystemGestureExclusionRects(rects);
            }
        });
    }

    @Override
    public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onMainRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_PERMISSIONS) {
            boolean ok = grantResults.length > 0;
            for (int r : grantResults) {
                ok &= r == PackageManager.PERMISSION_GRANTED;
            }
            onPermissions(ok);
        }
    }

    @Override
    public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        super.onMainActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_ENABLE) {
            onEnabled(resultCode == Activity.RESULT_OK);
        }
    }

    @Override
    public void onMainDestroy() {
        btClose();
        super.onMainDestroy();
    }

    // ----------------------------------------------------------------- Bluetooth

    private final UUID service = UUID.fromString("7d2f6a1c-52b6-4e0b-9a51-3f0c8e5d1a77");
    private BluetoothAdapter adapter;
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


    private void emit(String kind, int peer, String text) {
        events.add(kind + "|" + peer + "|" + (text == null ? "" : text.replace('\n', ' ')));
    }

    // ------------------------------------------------- called by the game

    /** Everything that has happened since the last call, one event per line: kind|peer|text. */
    @UsedByGodot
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

    @UsedByGodot
    public void btHost() {
        begin("host");
    }

    @UsedByGodot
    public void btScan() {
        begin("scan");
    }

    @UsedByGodot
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
    @UsedByGodot
    public void btSend(int peer, String line) {
        synchronized (links) {
            for (int i = 0; i < links.length; i++) {
                if (links[i] != null && (peer < 0 || peer == i)) {
                    links[i].send(line);
                }
            }
        }
    }

    @UsedByGodot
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
                        getActivity().unregisterReceiver(receiver);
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
                if (getActivity().checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) {
                    out.add(p);
                }
            }
        } else if (scanning && getActivity().checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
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
            getActivity().requestPermissions(need, REQ_PERMISSIONS);
            return;
        }
        go(what);
    }

    private void onPermissions(boolean granted) {
        String what = pending;
        if (what == null) {
            return;
        }
        if (!granted && Build.VERSION.SDK_INT >= 31) {
            pending = null;
            emit("state", -1, "denied");
            return;
        }
        go(what);        // on older Android a refusal only hides phones that were never paired
    }

    private void go(String what) {
        try {
            if (!adapter.isEnabled()) {
                getActivity().startActivityForResult(new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), REQ_ENABLE);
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

    private void onEnabled(boolean on) {
        String what = pending;
        if (what == null) {
            return;
        }
        if (!on) {
            pending = null;
            emit("state", -1, "off");
            return;
        }
        go(what);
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
            getActivity().startActivityForResult(i, REQ_DISCOVERABLE);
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
                    getActivity().registerReceiver(receiver, f, Context.RECEIVER_EXPORTED);
                } else {
                    getActivity().registerReceiver(receiver, f);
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
