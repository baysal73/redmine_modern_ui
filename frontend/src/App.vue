<script setup lang="ts">
import { LogOut, UserCog, FolderOpen, CalendarCheck, CalendarDays, ExternalLink, Keyboard, ListChecks, Package, Receipt, Search, Users, Menu, Moon, Plus, Smartphone, Sun, X } from 'lucide-vue-next';
import { computed, onMounted, onUnmounted, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { readConfig } from './api/client';
import { logoUrl } from './lib/brand';
import QuickCreate from './components/QuickCreate.vue';
import CommandPalette from './components/CommandPalette.vue';
import ShortcutHelp from './components/ShortcutHelp.vue';
import Avatar from './components/ui/Avatar.vue';
import { t } from './i18n';
import { loadMeta, store } from './lib/store';
import { toggleTheme } from './lib/theme';
import { dismiss, toasts } from './lib/toast';
import { hasUndo, undoLast } from './lib/undo';
import { ui } from './lib/ui';
import { installApp, pwa } from './lib/pwa';

const config = readConfig();
const router = useRouter();
const route = useRoute();
const navOpen = ref(false);
const logo = logoUrl(readConfig());
const dark = ref(document.documentElement.dataset.theme === 'dark');
const classicOpen = ref(readFlag('mui-classic-open'));
function readFlag(k: string) { try { return localStorage.getItem(k) === '1'; } catch { return false; } }
function onClassicToggle(e: Event) { try { localStorage.setItem('mui-classic-open', (e.target as HTMLDetailsElement).open ? '1' : '0'); } catch { /* storage unavailable */ } }
const classicUrl = `${config.root}/my/page`;
// Redmine signs out with a POST (and the CSRF token), so a plain link would not work
function logout() {
  const form = document.createElement('form');
  form.method = 'post'; form.action = `${config.root}/logout`;
  const tok = document.createElement('input');
  tok.type = 'hidden'; tok.name = 'authenticity_token';
  tok.value = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? config.csrf;
  form.appendChild(tok); document.body.appendChild(form); form.submit();
}
const user = computed(() => store.meta?.user);
// "Install app": the browser's dialog where there is one, otherwise (iPhone / iPad) a short how-to
const installHint = ref(false);
async function onInstall() { if (!(await installApp())) installHint.value = !installHint.value; }

const nav = computed(() => [
  { to: '/home', label: 'nav.home', icon: CalendarCheck },
  { to: '/issues', label: 'nav.issues', icon: ListChecks },
  ...(store.meta?.features?.contacts ? [{ to: '/contacts', label: 'nav.contacts', icon: Users }] : []),
  ...(store.meta?.features?.invoices ? [{ to: '/invoices', label: 'nav.invoices', icon: Receipt }] : []),
  ...(store.meta?.features?.calendar ? [{ to: '/calendar', label: 'nav.calendar', icon: CalendarDays }] : []),
  ...(store.meta?.features?.documents ? [{ to: '/documents', label: 'nav.documents', icon: FolderOpen }] : []),
  ...(store.meta?.features?.products ? [{ to: '/products', label: 'nav.products', icon: Package }] : []),
]);
const isActive = (to: string) => route.path === to || route.path.startsWith(to + '/');
function flipTheme() { toggleTheme(); dark.value = document.documentElement.dataset.theme === 'dark'; }
watch(() => route.fullPath, () => { navOpen.value = false; });

// Global shortcuts (ignored while typing or when a dialog is open)
let chord = false; let chordTimer: number | undefined;
function onKey(e: KeyboardEvent) {
  const el = e.target as HTMLElement;
  if ((e.ctrlKey || e.metaKey) && !e.shiftKey && !e.altKey && e.key.toLowerCase() === 'k') { e.preventDefault(); ui.palette = !ui.palette; return; }
  if ((e.ctrlKey || e.metaKey) && !e.shiftKey && e.key.toLowerCase() === 'z' && !['INPUT', 'SELECT', 'TEXTAREA'].includes(el.tagName) && !el.isContentEditable && hasUndo()) {
    e.preventDefault(); undoLast(); return;
  }
  if (['INPUT', 'SELECT', 'TEXTAREA'].includes(el.tagName) || el.isContentEditable || e.ctrlKey || e.metaKey || e.altKey) return;
  if (ui.quickCreate || ui.help || ui.palette) return;
  if (chord) {
    chord = false; window.clearTimeout(chordTimer);
    if (e.key === 'i') router.push('/issues'); else if (e.key === 'h') router.push('/home'); else if (e.key === 'k' && store.meta?.features?.contacts) router.push('/contacts'); else if (e.key === 'r' && store.meta?.features?.invoices) router.push('/invoices'); else if (e.key === 'p' && store.meta?.features?.products) router.push('/products'); else if (e.key === 'c' && store.meta?.features?.calendar) router.push('/calendar'); else if (e.key === 'd' && store.meta?.features?.documents) router.push('/documents');
    return;
  }
  if (e.key === 'c') { e.preventDefault(); ui.quickCreate = true; }
  else if (e.key === '?') { e.preventDefault(); ui.help = true; }
  else if (e.key === 'g') { chord = true; chordTimer = window.setTimeout(() => { chord = false; }, 1200); }
}
onMounted(() => { window.addEventListener('keydown', onKey); loadMeta().catch(() => {}); });
onUnmounted(() => window.removeEventListener('keydown', onKey));
</script>

<template>
  <a class="skip-link" href="#main">{{ t('a11y.skip') }}</a>
  <div class="shell">
    <button class="mobile-menu icon-btn" :aria-label="t('nav.menu')" @click="navOpen = true"><Menu :size="18" /></button>
    <div v-if="navOpen" class="scrim" @click="navOpen = false" />
    <aside class="sidebar" :class="{ open: navOpen }" :aria-label="t('nav.menu')">
      <div class="flex items-center justify-between px-3 pb-4 pt-2">
        <router-link to="/home" class="brand"><img v-if="logo" :src="logo" :alt="t('app.title')" class="brand-logo"><template v-else>{{ t('app.title') }}</template></router-link>
        <button class="icon-btn md:hidden" :aria-label="t('detail.close')" @click="navOpen = false"><X :size="16" /></button>
      </div>
      <button class="btn primary mx-2 mb-2 flex items-center justify-start gap-2" @click="ui.quickCreate = true">
        <Plus :size="16" /> {{ t('create.button') }} <kbd class="ml-auto">c</kbd>
      </button>
      <router-link v-if="store.meta?.features?.contacts_add" :to="{ path: '/contacts', query: { new: '1' } }" class="btn primary mx-2 mb-2 flex items-center justify-start gap-2">
        <Plus :size="16" /> {{ t('ct.new') }}
      </router-link>
      <router-link v-if="store.meta?.features?.invoices_add" :to="{ path: '/invoices', query: { new: '1' } }" class="btn primary mx-2 mb-2 flex items-center justify-start gap-2">
        <Plus :size="16" /> {{ t('inv.new') }}
      </router-link>
      <router-link v-if="store.meta?.features?.calendar_add" :to="{ path: '/calendar', query: { new: '1' } }" class="btn primary mx-2 mb-2 flex items-center justify-start gap-2">
        <Plus :size="16" /> {{ t('cal.new') }}
      </router-link>
      <router-link v-if="store.meta?.features?.products_add" :to="{ path: '/products', query: { new: '1' } }" class="btn primary mx-2 mb-2 flex items-center justify-start gap-2">
        <Plus :size="16" /> {{ t('pr.new') }}
      </router-link>
      <div class="mb-1" />
      <nav class="flex flex-col gap-0.5 px-2" aria-label="Main">
        <router-link v-for="n in nav" :key="n.to" :to="n.to" class="nav-item" :class="{ active: isActive(n.to) }">
          <component :is="n.icon" :size="17" aria-hidden="true" /> {{ t(n.label) }}
        </router-link>
      </nav>
      <details v-if="store.meta?.classic_menu?.length" class="classic-menu mt-4 px-2" :open="classicOpen" @toggle="onClassicToggle">
        <summary class="nav-heading">{{ t('nav.more') }}</summary>
        <nav class="flex flex-col gap-0.5" :aria-label="t('nav.more')">
          <a v-for="m in store.meta.classic_menu" :key="m.name" :href="m.url" class="nav-item muted-item">
            <ExternalLink :size="15" aria-hidden="true" /> {{ m.caption }}
          </a>
        </nav>
      </details>
      <div class="sidebar-foot">
        <div class="foot-icons">
          <button class="icon-btn" :title="`${t('palette.open')} (Ctrl K)`" :aria-label="t('palette.open')" @click="ui.palette = true"><Search :size="16" /></button>
          <button class="icon-btn" :title="`${t('nav.help')} (?)`" :aria-label="t('nav.help')" @click="ui.help = true"><Keyboard :size="16" /></button>
          <button class="icon-btn" :title="t('nav.theme')" :aria-label="t('nav.theme')" @click="flipTheme"><component :is="dark ? Sun : Moon" :size="16" /></button>
        </div>
        <button v-if="!pwa.installed && (pwa.canPrompt || pwa.iosHint)" class="nav-item" @click="onInstall"><Smartphone :size="17" /> {{ t('pwa.install') }}</button>
        <p v-if="installHint" class="install-hint">{{ t('pwa.ios_hint') }}</p>
        <a v-if="user?.admin" class="nav-item classic-switch" :href="classicUrl"><ExternalLink :size="17" /> {{ t('nav.classic') }}</a>
        <div v-if="user" class="foot-user"><Avatar :name="user.name" :size="26" /> <span class="truncate">{{ user.name }}</span></div>
        <div class="foot-row">
          <a class="nav-item" :href="`${config.root}/my/account`"><UserCog :size="16" /> {{ t('nav.account') }}</a>
          <button class="nav-item" @click="logout"><LogOut :size="16" /> {{ t('nav.logout') }}</button>
        </div>
      </div>
    </aside>
    <main id="main" tabindex="-1"><router-view /></main>
  </div>
  <QuickCreate v-if="ui.quickCreate" />
  <ShortcutHelp v-if="ui.help" />
  <CommandPalette v-if="ui.palette" />
  <div class="toasts" aria-live="polite">
    <div v-for="x in toasts" :key="x.id" class="toast" :class="x.kind" role="status">{{ x.text }}
      <button v-if="x.action" class="toast-action" @click="x.action.run(); dismiss(x.id)">{{ x.action.label }}</button></div>
  </div>
</template>
