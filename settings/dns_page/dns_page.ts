// Copyright 2026 LowRAM Chromium contributors
// Built-in DNS settings page — default AdGuard Parental Control DoH.

import 'chrome://resources/cr_elements/cr_button/cr_button.js';
import 'chrome://resources/cr_elements/cr_input/cr_input.js';
import 'chrome://resources/cr_elements/cr_radio_button/cr_radio_button.js';
import 'chrome://resources/cr_elements/cr_radio_group/cr_radio_group.js';
import 'chrome://resources/cr_elements/cr_shared_style.css.js';
import '../settings_page/settings_section.js';
import '../settings_shared.css.js';

import {PrefsMixin} from '/shared/settings/prefs/prefs_mixin.js';
import {PolymerElement} from 'chrome://resources/polymer/v3_0/polymer/polymer_bundled.min.js';

import type {SettingsPlugin} from '../settings_main/settings_plugin.js';

import {getTemplate} from './dns_page.html.js';

/**
 * Known DoH providers. Default for new profiles: AdGuard Parental Control.
 * URLs from https://adguard-dns.io/kb/general/dns-providers/
 */
const DOH_PROVIDERS: Record<string, {mode: string, templates: string}> = {
  adguard_family: {
    mode: 'secure',
    templates: 'https://family.adguard-dns.com/dns-query',
  },
  adguard_default: {
    mode: 'secure',
    templates: 'https://dns.adguard-dns.com/dns-query',
  },
  adguard_nonfiltering: {
    mode: 'secure',
    templates: 'https://unfiltered.adguard-dns.com/dns-query',
  },
  cloudflare: {
    mode: 'secure',
    templates: 'https://chrome.cloudflare-dns.com/dns-query',
  },
  cloudflare_family: {
    mode: 'secure',
    templates: 'https://family.cloudflare-dns.com/dns-query',
  },
  quad9: {
    mode: 'secure',
    templates: 'https://dns.quad9.net/dns-query',
  },
  google: {
    mode: 'secure',
    templates: 'https://dns.google/dns-query',
  },
  system: {
    mode: 'off',
    templates: '',
  },
};

const DEFAULT_PROVIDER = 'adguard_family';

const SettingsDnsPageElementBase = PrefsMixin(PolymerElement);

export class SettingsDnsPageElement extends SettingsDnsPageElementBase
    implements SettingsPlugin {
  static get is() {
    return 'settings-dns-page';
  }

  static get template() {
    return getTemplate();
  }

  static get properties() {
    return {
      selectedProvider_: {
        type: String,
        value: DEFAULT_PROVIDER,
      },
      customTemplate_: {
        type: String,
        value: '',
      },
      showCustom_: {
        type: Boolean,
        value: false,
      },
      statusText_: {
        type: String,
        value: '',
      },
    };
  }

  static get observers() {
    return [
      'onPrefsChanged_(prefs.dns_over_https.mode.*, prefs.dns_over_https.templates.*)',
    ];
  }

  declare private selectedProvider_: string;
  declare private customTemplate_: string;
  declare private showCustom_: boolean;
  declare private statusText_: string;

  override ready() {
    super.ready();
    this.syncFromPrefs_();
  }

  private onPrefsChanged_() {
    this.syncFromPrefs_();
  }

  private syncFromPrefs_() {
    const mode = (this.getPref('dns_over_https.mode').value as string) || 'off';
    const templates =
        (this.getPref('dns_over_https.templates').value as string) || '';

    let matched = false;
    for (const [key, cfg] of Object.entries(DOH_PROVIDERS)) {
      if (key === 'system') {
        if (mode === 'off' || mode === '') {
          this.selectedProvider_ = 'system';
          matched = true;
          break;
        }
        continue;
      }
      if (mode === 'secure' && this.templatesMatch_(templates, cfg.templates)) {
        this.selectedProvider_ = key;
        matched = true;
        break;
      }
    }
    if (!matched) {
      if (mode === 'secure' && templates) {
        this.selectedProvider_ = 'custom';
        this.customTemplate_ = templates;
        this.showCustom_ = true;
      } else if (mode === 'automatic') {
        // Treat automatic as system-ish display
        this.selectedProvider_ = 'system';
      } else {
        this.selectedProvider_ = DEFAULT_PROVIDER;
      }
    }
    this.showCustom_ = this.selectedProvider_ === 'custom';
    this.statusText_ = this.buildStatus_(mode, templates);
  }

  private templatesMatch_(a: string, b: string): boolean {
    const norm = (s: string) => s.trim().replace(/\/$/, '').toLowerCase();
    if (norm(a) === norm(b)) {
      return true;
    }
    // Allow space-separated multi-template prefs
    return a.split(/\s+/).map(norm).includes(norm(b));
  }

  private buildStatus_(mode: string, templates: string): string {
    if (mode === 'off' || !mode) {
      return 'Secure DNS is off — using system DNS';
    }
    if (mode === 'automatic') {
      return 'Automatic mode';
    }
    return templates ? `Secure · ${templates}` : 'Secure (no template set)';
  }

  private onProviderChanged_(e: CustomEvent<{value: string}>) {
    const name = e.detail.value;
    this.selectedProvider_ = name;
    this.showCustom_ = name === 'custom';
    if (name === 'custom') {
      return;
    }
    const cfg = DOH_PROVIDERS[name];
    if (!cfg) {
      return;
    }
    this.applyDns_(cfg.mode, cfg.templates);
  }

  private onApplyCustom_() {
    const t = (this.customTemplate_ || '').trim();
    if (!t.startsWith('https://')) {
      this.statusText_ = 'Custom URL must start with https://';
      return;
    }
    this.applyDns_('secure', t);
  }

  private applyDns_(mode: string, templates: string) {
    // Set templates first when enabling secure mode (Chromium order).
    if (mode === 'secure') {
      this.setPrefValue('dns_over_https.templates', templates);
      this.setPrefValue('dns_over_https.mode', 'secure');
    } else {
      this.setPrefValue('dns_over_https.mode', mode);
      this.setPrefValue('dns_over_https.templates', '');
    }
    this.statusText_ = this.buildStatus_(mode, templates);
  }

  // SettingsPlugin — search integration no-op for now
  searchContents() {
    return Promise.resolve({canceled: false, matchCount: 0, wasClearSearch: true});
  }
}

declare global {
  interface HTMLElementTagNameMap {
    'settings-dns-page': SettingsDnsPageElement;
  }
}

customElements.define(SettingsDnsPageElement.is, SettingsDnsPageElement);
