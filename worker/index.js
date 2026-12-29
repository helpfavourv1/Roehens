// The sample camera: a moving test picture as MJPEG and as a single snapshot.
// Every other path is served from website/ before this code runs.
import frames from './frames.js';

const FPS = 4;
// The stream ends after a minute to stay inside the free plan's CPU limit;
// the app reconnects by itself.
const MAX_FRAMES = FPS * 60;

// Each frame is built once, when the Worker starts.
const jpegs = frames.map((f) => Uint8Array.from(atob(f), (c) => c.charCodeAt(0)));
const enc = new TextEncoder();
const parts = jpegs.map((jpeg) => {
  const head = enc.encode(`--frame\r\nContent-Type: image/jpeg\r\nContent-Length: ${jpeg.length}\r\n\r\n`);
  const part = new Uint8Array(head.length + jpeg.length + 2);
  part.set(head);
  part.set(jpeg, head.length);
  part.set(enc.encode('\r\n'), head.length + jpeg.length);
  return part;
});

export default {
  async fetch(request) {
    const { pathname } = new URL(request.url);
    const now = Math.floor((Date.now() / 1000) * FPS);
    if (pathname === '/sample/snapshot.jpg') {
      return new Response(jpegs[now % jpegs.length], {
        headers: { 'Content-Type': 'image/jpeg', 'Cache-Control': 'no-store' },
      });
    }
    if (pathname === '/sample/stream.mjpg') {
      let sent = 0;
      let open = true;
      const body = new ReadableStream({
        async pull(controller) {
          if (sent > 0) await new Promise((r) => setTimeout(r, 1000 / FPS));
          if (!open) return;
          controller.enqueue(parts[(now + sent) % parts.length]);
          if (++sent >= MAX_FRAMES) controller.close();
        },
        cancel() {
          open = false;
        },
      });
      return new Response(body, {
        headers: {
          'Content-Type': 'multipart/x-mixed-replace; boundary=frame',
          'Cache-Control': 'no-store',
        },
      });
    }
    return new Response('Not found', { status: 404 });
  },
};
