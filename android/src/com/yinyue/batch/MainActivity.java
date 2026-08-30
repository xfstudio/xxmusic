package com.xiaoxiao.music;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.DownloadManager;
import android.content.Context;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.util.Log;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

public final class MainActivity extends Activity {
    private static final String TAG = "XiaoXiaoMusic";
    private WebView webView;

    @Override
    @SuppressLint({"SetJavaScriptEnabled", "JavascriptInterface"})
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        webView = new WebView(this);
        webView.setWebViewClient(new WebViewClient());
        webView.setWebChromeClient(new WebChromeClient());

        WebSettings settings = webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(true);
        settings.setAllowContentAccess(true);
        settings.setAllowUniversalAccessFromFileURLs(true);
        settings.setMediaPlaybackRequiresUserGesture(false);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            settings.setMixedContentMode(WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && Build.VERSION.SDK_INT <= Build.VERSION_CODES.P) {
            if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(new String[]{Manifest.permission.WRITE_EXTERNAL_STORAGE}, 1001);
            }
        }

        webView.addJavascriptInterface(new MusicBridge(getApplicationContext()), "MusicBridge");
        setContentView(webView);
        webView.loadUrl("file:///android_asset/index.html");
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
            return;
        }
        super.onBackPressed();
    }

    public static final class MusicBridge {
        private static final long MIN_DOWNLOAD_BYTES = 200L * 1024L;
        private final Context context;

        MusicBridge(Context context) {
            this.context = context;
        }

        @JavascriptInterface
        public String fetch(String urlText) {
            HttpURLConnection connection = null;
            try {
                URL url = new URL(urlText);
                if (!isAllowed(url)) {
                    throw new IllegalArgumentException("请求地址不被允许");
                }

                connection = (HttpURLConnection) url.openConnection();
                connection.setRequestMethod("GET");
                connection.setConnectTimeout(15000);
                connection.setReadTimeout(20000);
                connection.setRequestProperty("User-Agent", "Mozilla/5.0 XiaoXiaoMusic/1.3");
                connection.setRequestProperty("Accept", "*/*");
                connection.setUseCaches(false);

                int status = connection.getResponseCode();
                InputStream stream = status >= 400 ? connection.getErrorStream() : connection.getInputStream();
                String body = readFully(stream);
                if (status >= 400) {
                    throw new IllegalStateException("HTTP " + status + ": " + body);
                }
                return body;
            } catch (Exception error) {
                Log.w(TAG, "Native fetch failed", error);
                return "{\"error\":\"" + escapeJson(error.getMessage()) + "\"}";
            } finally {
                if (connection != null) {
                    connection.disconnect();
                }
            }
        }

        @JavascriptInterface
        public String probe(String urlText) {
            try {
                URL url = new URL(urlText);
                if (!isAllowed(url)) {
                    throw new IllegalArgumentException("请求地址不被允许");
                }

                ProbeResult head = probeHead(url);
                if (head.ok && head.bytes > 0) {
                    return head.toJson();
                }

                ProbeResult range = probeRange(url);
                if (range.ok) {
                    return range.toJson();
                }

                return head.toJson();
            } catch (Exception error) {
                Log.w(TAG, "Native probe failed", error);
                return "{\"ok\":false,\"error\":\"" + escapeJson(error.getMessage()) + "\"}";
            }
        }

        @JavascriptInterface
        public String download(String urlText, String fileName) {
            try {
                URL url = new URL(urlText);
                if (!isAllowed(url)) {
                    throw new IllegalArgumentException("请求地址不被允许");
                }
                DownloadManager downloadManager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
                if (downloadManager == null) {
                    throw new IllegalStateException("系统下载服务不可用");
                }

                String safeName = sanitizeFileName(fileName);
                DownloadManager.Request request = new DownloadManager.Request(Uri.parse(url.toString()));
                request.setTitle(safeName);
                request.setDescription("笑笑音乐");
                request.setMimeType(mimeTypeFor(safeName));
                request.setAllowedOverMetered(true);
                request.setAllowedOverRoaming(true);
                request.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
                request.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, "笑笑音乐/" + safeName);

                long ticket = downloadManager.enqueue(request);
                return "{\"ok\":true,\"ticket\":\"" + ticket + "\",\"fileName\":\"" + escapeJson(safeName) + "\"}";
            } catch (Exception error) {
                Log.w(TAG, "Native download failed", error);
                return "{\"ok\":false,\"error\":\"" + escapeJson(error.getMessage()) + "\"}";
            }
        }

        @JavascriptInterface
        public String downloadStatus(String ticket) {
            Cursor cursor = null;
            try {
                long downloadId = Long.parseLong(ticket);
                DownloadManager downloadManager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
                if (downloadManager == null) {
                    throw new IllegalStateException("系统下载服务不可用");
                }

                DownloadManager.Query query = new DownloadManager.Query().setFilterById(downloadId);
                cursor = downloadManager.query(query);
                if (cursor == null || !cursor.moveToFirst()) {
                    return "{\"ok\":true,\"status\":1,\"bytes\":0,\"total\":0}";
                }

                int status = readInt(cursor, DownloadManager.COLUMN_STATUS, 1);
                int reason = readInt(cursor, DownloadManager.COLUMN_REASON, 0);
                long bytes = readLong(cursor, DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR, 0);
                long total = readLong(cursor, DownloadManager.COLUMN_TOTAL_SIZE_BYTES, 0);
                String localUri = readString(cursor, DownloadManager.COLUMN_LOCAL_URI);
                String path = localUri;
                if (localUri != null && localUri.startsWith("file://")) {
                    path = Uri.parse(localUri).getPath();
                }
                if (status == DownloadManager.STATUS_SUCCESSFUL && path != null && path.length() > 0) {
                    File file = new File(path);
                    if (file.exists() && file.length() > 0) {
                        bytes = file.length();
                        total = bytes;
                    }
                }

                return "{\"ok\":true,"
                        + "\"status\":" + status + ","
                        + "\"reason\":" + reason + ","
                        + "\"bytes\":" + bytes + ","
                        + "\"total\":" + total + ","
                        + "\"localUri\":\"" + escapeJson(localUri) + "\","
                        + "\"path\":\"" + escapeJson(path) + "\"}";
            } catch (Exception error) {
                Log.w(TAG, "Native download status failed", error);
                return "{\"ok\":false,\"error\":\"" + escapeJson(error.getMessage()) + "\"}";
            } finally {
                if (cursor != null) {
                    cursor.close();
                }
            }
        }

        @JavascriptInterface
        public String deleteDownload(String ticket) {
            try {
                long downloadId = Long.parseLong(ticket);
                DownloadManager downloadManager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
                if (downloadManager == null) {
                    throw new IllegalStateException("系统下载服务不可用");
                }
                int removed = downloadManager.remove(downloadId);
                return "{\"ok\":true,\"removed\":" + removed + "}";
            } catch (Exception error) {
                Log.w(TAG, "Native download delete failed", error);
                return "{\"ok\":false,\"error\":\"" + escapeJson(error.getMessage()) + "\"}";
            }
        }

        private static boolean isAllowed(URL url) {
            String scheme = url.getProtocol();
            String host = url.getHost();
            String lowerHost = host == null ? "" : host.toLowerCase();
            return "https".equalsIgnoreCase(scheme)
                    && ("kuwo.cn".equalsIgnoreCase(lowerHost)
                    || lowerHost.endsWith(".kuwo.cn")
                    || "lrclib.net".equalsIgnoreCase(lowerHost)
                    || lowerHost.endsWith(".lrclib.net"));
        }

        private static ProbeResult probeHead(URL url) {
            HttpURLConnection connection = null;
            try {
                connection = (HttpURLConnection) url.openConnection();
                connection.setRequestMethod("HEAD");
                connection.setConnectTimeout(12000);
                connection.setReadTimeout(12000);
                connection.setRequestProperty("User-Agent", "Mozilla/5.0 XiaoXiaoMusic/1.3");
                connection.setRequestProperty("Accept", "*/*");
                connection.setUseCaches(false);
                int status = connection.getResponseCode();
                if (status >= 400) {
                    return ProbeResult.error("HTTP " + status);
                }
                return ProbeResult.ok(
                        headerLong(connection, "Content-Length", 0),
                        0,
                        false,
                        connection.getContentType());
            } catch (Exception error) {
                return ProbeResult.error(error.getMessage());
            } finally {
                if (connection != null) {
                    connection.disconnect();
                }
            }
        }

        private static ProbeResult probeRange(URL url) {
            HttpURLConnection connection = null;
            try {
                connection = (HttpURLConnection) url.openConnection();
                connection.setRequestMethod("GET");
                connection.setConnectTimeout(12000);
                connection.setReadTimeout(16000);
                connection.setRequestProperty("User-Agent", "Mozilla/5.0 XiaoXiaoMusic/1.3");
                connection.setRequestProperty("Accept", "*/*");
                connection.setRequestProperty("Range", "bytes=0-" + (MIN_DOWNLOAD_BYTES - 1));
                connection.setUseCaches(false);
                int status = connection.getResponseCode();
                if (status >= 400) {
                    return ProbeResult.error("HTTP " + status);
                }

                long total = parseContentRangeTotal(connection.getHeaderField("Content-Range"));
                long declared = headerLong(connection, "Content-Length", 0);
                long sampleBytes = readLimited(connection.getInputStream(), MIN_DOWNLOAD_BYTES);
                boolean complete = sampleBytes < MIN_DOWNLOAD_BYTES && (declared == 0 || declared <= MIN_DOWNLOAD_BYTES);
                long bytes = total > 0 ? total : (status == HttpURLConnection.HTTP_OK && declared > 0 ? declared : (complete ? sampleBytes : 0));
                return ProbeResult.ok(bytes, sampleBytes, complete, connection.getContentType());
            } catch (Exception error) {
                return ProbeResult.error(error.getMessage());
            } finally {
                if (connection != null) {
                    connection.disconnect();
                }
            }
        }

        private static long readLimited(InputStream stream, long maxBytes) throws Exception {
            if (stream == null) {
                return 0;
            }
            byte[] buffer = new byte[8192];
            long total = 0;
            int count;
            while (total < maxBytes && (count = stream.read(buffer, 0, (int) Math.min(buffer.length, maxBytes - total))) != -1) {
                total += count;
            }
            stream.close();
            return total;
        }

        private static long headerLong(HttpURLConnection connection, String name, long fallback) {
            try {
                String value = connection.getHeaderField(name);
                if (value == null || value.length() == 0) {
                    return fallback;
                }
                return Long.parseLong(value);
            } catch (Exception error) {
                return fallback;
            }
        }

        private static long parseContentRangeTotal(String value) {
            if (value == null) {
                return 0;
            }
            int slash = value.lastIndexOf('/');
            if (slash < 0 || slash + 1 >= value.length()) {
                return 0;
            }
            try {
                return Long.parseLong(value.substring(slash + 1).trim());
            } catch (Exception error) {
                return 0;
            }
        }

        private static final class ProbeResult {
            final boolean ok;
            final long bytes;
            final long sampleBytes;
            final boolean complete;
            final String contentType;
            final String error;

            private ProbeResult(boolean ok, long bytes, long sampleBytes, boolean complete, String contentType, String error) {
                this.ok = ok;
                this.bytes = Math.max(bytes, 0);
                this.sampleBytes = Math.max(sampleBytes, 0);
                this.complete = complete;
                this.contentType = contentType == null ? "" : contentType;
                this.error = error == null ? "" : error;
            }

            static ProbeResult ok(long bytes, long sampleBytes, boolean complete, String contentType) {
                return new ProbeResult(true, bytes, sampleBytes, complete, contentType, "");
            }

            static ProbeResult error(String error) {
                return new ProbeResult(false, 0, 0, false, "", error);
            }

            String toJson() {
                if (!ok) {
                    return "{\"ok\":false,\"error\":\"" + escapeJson(error) + "\"}";
                }
                return "{\"ok\":true,"
                        + "\"bytes\":" + bytes + ","
                        + "\"sampleBytes\":" + sampleBytes + ","
                        + "\"complete\":" + complete + ","
                        + "\"contentType\":\"" + escapeJson(contentType) + "\"}";
            }
        }

        private static String readFully(InputStream stream) throws Exception {
            if (stream == null) {
                return "";
            }
            byte[] buffer = new byte[8192];
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            int count;
            while ((count = stream.read(buffer)) != -1) {
                output.write(buffer, 0, count);
            }
            return new String(output.toByteArray(), StandardCharsets.UTF_8);
        }

        private static int readInt(Cursor cursor, String column, int fallback) {
            int index = cursor.getColumnIndex(column);
            return index >= 0 ? cursor.getInt(index) : fallback;
        }

        private static long readLong(Cursor cursor, String column, long fallback) {
            int index = cursor.getColumnIndex(column);
            return index >= 0 ? cursor.getLong(index) : fallback;
        }

        private static String readString(Cursor cursor, String column) {
            int index = cursor.getColumnIndex(column);
            if (index < 0 || cursor.isNull(index)) {
                return "";
            }
            return cursor.getString(index);
        }

        private static String sanitizeFileName(String value) {
            String name = value == null ? "music.mp3" : value.trim();
            name = name.replaceAll("[\\\\/:*?\"<>|]+", " ").replaceAll("\\s+", " ");
            if (name.length() == 0) {
                name = "music.mp3";
            }
            if (name.length() > 120) {
                int dot = name.lastIndexOf('.');
                String suffix = dot > 0 ? name.substring(dot) : ".mp3";
                name = name.substring(0, Math.min(110, name.length())).trim() + suffix;
            }
            return name;
        }

        private static String mimeTypeFor(String fileName) {
            String lower = fileName.toLowerCase();
            if (lower.endsWith(".flac")) {
                return "audio/flac";
            }
            if (lower.endsWith(".aac")) {
                return "audio/aac";
            }
            if (lower.endsWith(".ogg")) {
                return "audio/ogg";
            }
            return "audio/mpeg";
        }

        private static String escapeJson(String value) {
            if (value == null) {
                return "";
            }
            return value
                    .replace("\\", "\\\\")
                    .replace("\"", "\\\"")
                    .replace("\n", "\\n")
                    .replace("\r", "\\r");
        }
    }
}
