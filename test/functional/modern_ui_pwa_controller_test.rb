# frozen_string_literal: true

require_relative '../test_helper'

# Installable web app: manifest, service worker and icons load without a session (the browser fetches them so).
class ModernUiPwaControllerTest < Redmine::ControllerTest
  include ModernUiTestHelpers
  fixtures(*FIXTURES)

  def test_manifest_is_public_and_describes_the_app
    with_settings login_required: '1', app_title: 'Acme CRM' do
      get :manifest
    end
    assert_response :success
    assert_equal 'application/manifest+json', response.media_type
    m = JSON.parse(response.body)
    assert_equal 'Acme CRM', m['name']
    assert_equal 'standalone', m['display']
    assert_equal '/app/', m['start_url']
    assert_equal '/app/', m['scope']
    assert_equal %w[any any maskable], m['icons'].map { |i| i['purpose'] }
  end

  def test_manifest_uses_the_configured_name_colour_and_icon
    icon = "data:image/png;base64,#{Base64.strict_encode64('png-bytes')}"
    with_plugin_settings('app_name' => 'EUBA', 'brand_primary' => '#1d194e', 'app_icon_data' => icon) do
      get :manifest
      m = JSON.parse(response.body)
      assert_equal 'EUBA', m['name']
      assert_equal '#1d194e', m['theme_color']
      assert_equal ['/app/icon/512'], m['icons'].map { |i| i['src'] }

      get :icon, params: { variant: '192' }
      assert_equal 'png-bytes', response.body
    end
  end

  def test_builtin_icon
    get :icon, params: { variant: 'maskable' }
    assert_response :success
    assert_equal 'image/png', response.media_type
    assert response.body.start_with?("\x89PNG".b)
  end

  def test_service_worker_scope_and_no_caching
    with_settings login_required: '1' do
      get :service_worker
    end
    assert_response :success
    assert_equal 'text/javascript', response.media_type
    assert_equal '/app/', response.headers['Service-Worker-Allowed']
    assert_includes response.body, "addEventListener('fetch'"
    assert_not_includes response.body, 'caches.'
  end
end
