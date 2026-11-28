// Installable web app: registers the service worker and offers "Install app" where the browser allows it.
// Chrome / Edge / Android hand out an install prompt; iPhone / iPad Safari only installs via Share -> Add to Home Screen.
import { reactive } from 'vue';

interface InstallPrompt extends Event { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> }

const standalone = () => window.matchMedia('(display-mode: standalone)').matches || (navigator as { standalone?: boolean }).standalone === true;
const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

export const pwa = reactive({ canPrompt: false, iosHint: ios && !standalone(), installed: standalone() });
let deferred: InstallPrompt | null = null;

export function setupPwa(base: string) {
  if ('serviceWorker' in navigator && window.isSecureContext) {
    navigator.serviceWorker.register(`${base}/sw.js`, { scope: `${base}/` }).catch(() => {});
  }
  window.addEventListener('beforeinstallprompt', (e) => { e.preventDefault(); deferred = e as InstallPrompt; pwa.canPrompt = true; });
  window.addEventListener('appinstalled', () => { deferred = null; pwa.canPrompt = false; pwa.installed = true; });
}

// true when the browser's own dialog was shown; false means: explain the manual way (iOS)
export async function installApp(): Promise<boolean> {
  if (!deferred) return false;
  await deferred.prompt();
  await deferred.userChoice.catch(() => null);
  deferred = null; pwa.canPrompt = false;
  return true;
}
