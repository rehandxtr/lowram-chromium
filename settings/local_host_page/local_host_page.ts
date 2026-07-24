// Copyright 2026 LowRAM Chromium contributors
// Local static website hosting controls.

import 'chrome://resources/cr_elements/cr_button/cr_button.js';
import 'chrome://resources/cr_elements/cr_input/cr_input.js';
import 'chrome://resources/cr_elements/cr_shared_style.css.js';
import '../controls/settings_toggle_button.js';
import '../settings_page/settings_section.js';
import '../settings_shared.css.js';

import {sendWithPromise} from 'chrome://resources/js/cr.js';
import {OpenWindowProxyImpl} from 'chrome://resources/js/open_window_proxy.js';
import {PolymerElement} from 'chrome://resources/polymer/v3_0/polymer/polymer_bundled.min.js';

import type {SettingsPlugin} from '../settings_main/settings_plugin.js';
import {getTemplate} from './local_host_page.html.js';

export class SettingsLocalHostPageElement extends PolymerElement implements
    SettingsPlugin {
  static get is() {
    return 'settings-local-host-page';
  }

  static get template() {
    return getTemplate();
  }

  static get properties() {
    return {
      port_: {type: String, value: '8765'},
      rootPath_: {type: String, value: ''},
      localhostOnly_: {type: Boolean, value: true},
      serverStatus_: {type: String, value: 'Server stopped'},
      statusClass_: {type: String, value: ''},
    };
  }

  declare private port_: string;
  declare private rootPath_: string;
  declare private localhostOnly_: boolean;
  declare private serverStatus_: string;
  declare private statusClass_: string;

  override ready() {
    super.ready();
    this.onRefreshStatus_();
  }

  private async onStart_() {
    const port = parseInt(this.port_, 10) || 8765;
    try {
      const res = await sendWithPromise(
          'localHostStart', port, this.rootPath_, this.localhostOnly_) as {
        ok: boolean,
        message: string,
        url?: string,
      };
      this.serverStatus_ = res.message || (res.ok ? 'Running' : 'Failed');
      this.statusClass_ = res.ok ? 'running' : '';
    } catch (_e) {
      this.serverStatus_ =
          'Start failed — needs compiled LowramLocalHostHandler';
      this.statusClass_ = '';
    }
  }

  private async onStop_() {
    try {
      const res = await sendWithPromise('localHostStop') as {message: string};
      this.serverStatus_ = res.message || 'Stopped';
      this.statusClass_ = '';
    } catch (_e) {
      this.serverStatus_ = 'Stop failed (handler missing)';
    }
  }

  private async onRefreshStatus_() {
    try {
      const res = await sendWithPromise('localHostStatus') as {
        running: boolean,
        message: string,
        url?: string,
      };
      this.serverStatus_ = res.message;
      this.statusClass_ = res.running ? 'running' : '';
    } catch (_e) {
      this.serverStatus_ = 'Server stopped (status unavailable pre-build)';
      this.statusClass_ = '';
    }
  }

  private async onOpen_() {
    try {
      const res = await sendWithPromise('localHostStatus') as {
        running: boolean,
        url?: string,
      };
      const url = res.url || `http://127.0.0.1:${this.port_}/`;
      OpenWindowProxyImpl.getInstance().openUrl(url);
    } catch (_e) {
      OpenWindowProxyImpl.getInstance().openUrl(
          `http://127.0.0.1:${this.port_}/`);
    }
  }

  searchContents() {
    return Promise.resolve(
        {canceled: false, matchCount: 0, wasClearSearch: true});
  }
}

declare global {
  interface HTMLElementTagNameMap {
    'settings-local-host-page': SettingsLocalHostPageElement;
  }
}

customElements.define(
    SettingsLocalHostPageElement.is, SettingsLocalHostPageElement);
