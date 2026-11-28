# frozen_string_literal: true

# Makes the new UI installable as a web app (PWA): manifest, service worker and icons.
# These files hold no user data and must load before sign-in (the browser fetches the manifest without cookies),
# so they are public. The service worker caches nothing: every page and API call goes to the server as before; only
# when the device is offline it shows a short notice instead of the browser's error page.
class ModernUiPwaController < ApplicationController
  layout false
  skip_before_action :check_if_login_required, raise: false
  skip_before_action :check_password_change, :check_twofa_activation, raise: false
  # Rails refuses JavaScript answers to non-XHR GETs (against cross-site <script> embedding of private data);
  # the service worker is the same public text for everyone, and the browser loads it exactly like that.
  skip_forgery_protection only: :service_worker

  ICON_FILES = { '192' => 'pwa-192.png', '512' => 'pwa-512.png', 'maskable' => 'pwa-maskable-512.png', 'apple' => 'pwa-apple-180.png' }.freeze
  DEFAULT_THEME = '#4452c8'

  # GET /app/manifest.webmanifest
  def manifest
    base = app_base
    custom = RedmineModernUi.app_icon_data.present?
    icons = if custom
              [{ src: "#{base}/icon/512", sizes: '192x192 512x512', type: 'image/png', purpose: 'any' }]
            else
              [{ src: "#{base}/icon/192", sizes: '192x192', type: 'image/png', purpose: 'any' },
               { src: "#{base}/icon/512", sizes: '512x512', type: 'image/png', purpose: 'any' },
               { src: "#{base}/icon/maskable", sizes: '512x512', type: 'image/png', purpose: 'maskable' }]
            end
    shortcuts = [{ name: l(:label_issue_plural), url: "#{base}/issues" }]
    shortcuts << { name: l(:label_calendar), url: "#{base}/calendar" } if RedmineModernUi::CalendarBackend.current
    name = RedmineModernUi.app_name
    expires_in 1.hour, public: true
    render json: {
      id: "#{base}/", name: name, short_name: name, lang: current_language.to_s,
      start_url: "#{base}/", scope: "#{base}/", display: 'standalone',
      theme_color: theme_color, background_color: '#ffffff', icons: icons, shortcuts: shortcuts
    }, content_type: 'application/manifest+json'
  end

  # GET /app/sw.js
  def service_worker
    response.headers['Service-Worker-Allowed'] = "#{app_base}/"
    response.headers['Cache-Control'] = 'no-cache'
    render plain: service_worker_source, content_type: 'text/javascript'
  end

  # GET /app/icon/:variant (192 | 512 | maskable | apple): the uploaded icon, or the built-in one
  def icon
    response.headers['X-Content-Type-Options'] = 'nosniff'
    expires_in 1.day, public: true
    if (data = RedmineModernUi.app_icon_data)
      send_data Base64.strict_decode64(data.split(',', 2).last), type: 'image/png', disposition: 'inline'
    else
      file = ICON_FILES.fetch(params[:variant].to_s, ICON_FILES['512'])
      send_file File.join(Redmine::Plugin.find(:redmine_modern_ui).directory, 'assets', 'images', file), type: 'image/png', disposition: 'inline'
    end
  rescue ArgumentError
    head :not_found
  end

  private

  def app_base
    "#{Redmine::Utils.relative_url_root}/#{RedmineModernUi.base_path}"
  end

  def theme_color
    RedmineModernUi.brand_color('brand_primary') || DEFAULT_THEME
  end

  def service_worker_source
    page = <<~HTML
      <!DOCTYPE html><html lang="#{ERB::Util.h(current_language)}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
      <title>#{ERB::Util.h(RedmineModernUi.app_name)}</title><style>body{font:16px/1.5 system-ui,sans-serif;margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#f6f7f9;color:#171a21;text-align:center;padding:24px;box-sizing:border-box}
      button{font:inherit;margin-top:16px;padding:10px 18px;border-radius:10px;border:0;background:#{theme_color};color:#fff}</style></head>
      <body><div><h1 style="font-size:1.2rem">#{ERB::Util.h(l(:modern_ui_offline_title))}</h1><p>#{ERB::Util.h(l(:modern_ui_offline_text))}</p>
      <button onclick="location.reload()">#{ERB::Util.h(l(:modern_ui_offline_retry))}</button></div></body></html>
    HTML
    <<~JS
      // Service worker of the installable web app. It deliberately caches nothing (no customer data on the device);
      // it only answers page loads with a short notice while the device is offline.
      const OFFLINE_PAGE = #{page.to_json};
      self.addEventListener('install', () => self.skipWaiting());
      self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
      self.addEventListener('fetch', (event) => {
        if (event.request.mode !== 'navigate') return;
        event.respondWith(fetch(event.request).catch(() => new Response(OFFLINE_PAGE, { headers: { 'Content-Type': 'text/html; charset=utf-8' } })));
      });
    JS
  end
end
