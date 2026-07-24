// Copyright 2026 LowRAM Chromium contributors
// Built-in Memory Tools: architecture, hibernation, per-tab CPU/RAM.

import 'chrome://resources/cr_elements/cr_button/cr_button.js';
import 'chrome://resources/cr_elements/cr_radio_button/cr_radio_button.js';
import 'chrome://resources/cr_elements/cr_radio_group/cr_radio_group.js';
import 'chrome://resources/cr_elements/cr_shared_style.css.js';
import '../controls/controlled_radio_button.js';
import '../controls/settings_radio_group.js';
import '../controls/settings_toggle_button.js';
import '../settings_page/settings_section.js';
import '../settings_shared.css.js';

import {PrefsMixin} from '/shared/settings/prefs/prefs_mixin.js';
import {sendWithPromise} from 'chrome://resources/js/cr.js';
import {OpenWindowProxyImpl} from 'chrome://resources/js/open_window_proxy.js';
import {PolymerElement} from 'chrome://resources/polymer/v3_0/polymer/polymer_bundled.min.js';

import type {SettingsPlugin} from '../settings_main/settings_plugin.js';

import {getTemplate} from './memory_tools_page.html.js';

// Must match MemorySaverModeState / Aggressiveness in performance_metrics_proxy
const MemorySaverModeState = {
  DISABLED: 0,
  DEPRECATED: 1,
  ENABLED: 2,
};

const MemorySaverModeAggressiveness = {
  CONSERVATIVE: 0,
  MEDIUM: 1,
  AGGRESSIVE: 2,
};

interface TabResourceRow {
  id: number;
  title: string;
  url: string;
  memoryKb: number;
  memoryLabel: string;
  cpu: number;
  cpuLabel: string;
  stateLabel: string;
  stateClass: string;
  canHibernate: boolean;
  isHibernated: boolean;
}

const SettingsMemoryToolsPageElementBase = PrefsMixin(PolymerElement);

export class SettingsMemoryToolsPageElement extends
    SettingsMemoryToolsPageElementBase implements SettingsPlugin {
  static get is() {
    return 'settings-memory-tools-page';
  }

  static get template() {
    return getTemplate();
  }

  static get properties() {
    return {
      architecturePreset_: {type: String, value: 'ultra'},
      memorySaverOff_: {
        type: Array,
        value: () => [MemorySaverModeState.DISABLED],
      },
      memorySaverOn_: {
        type: Array,
        value: () => [MemorySaverModeState.ENABLED],
      },
      isMemorySaverOn_: {type: Boolean, value: true},
      tabs_: {type: Array, value: () => []},
      hibernateStatus_: {type: String, value: 'Ready'},
      refreshSeconds_: {type: Number, value: 5},
    };
  }

  static get observers() {
    return [
      'onMemorySaverPref_(prefs.performance_tuning.high_efficiency_mode.state.value)',
      'onAggressivenessPref_(prefs.performance_tuning.high_efficiency_mode.aggressiveness.value)',
    ];
  }

  declare private architecturePreset_: string;
  declare private memorySaverOff_: number[];
  declare private memorySaverOn_: number[];
  declare private isMemorySaverOn_: boolean;
  declare private tabs_: TabResourceRow[];
  declare private hibernateStatus_: string;
  declare private refreshSeconds_: number;

  private refreshTimer_: number = 0;

  override ready() {
    super.ready();
    this.syncArchitectureFromPrefs_();
    this.refreshTabs_();
    this.refreshTimer_ = window.setInterval(
        () => this.refreshTabs_(), this.refreshSeconds_ * 1000);
  }

  override disconnectedCallback() {
    super.disconnectedCallback();
    if (this.refreshTimer_) {
      clearInterval(this.refreshTimer_);
    }
  }

  private onMemorySaverPref_(value: number) {
    this.isMemorySaverOn_ = value !== MemorySaverModeState.DISABLED;
    this.syncArchitectureFromPrefs_();
  }

  private onAggressivenessPref_(_value: number) {
    this.syncArchitectureFromPrefs_();
  }

  private syncArchitectureFromPrefs_() {
    try {
      const state =
          this.getPref<number>(
                  'performance_tuning.high_efficiency_mode.state')
              .value;
      const agg =
          this.getPref<number>(
                  'performance_tuning.high_efficiency_mode.aggressiveness')
              .value;
      if (state === MemorySaverModeState.DISABLED) {
        this.architecturePreset_ = 'balanced';
        return;
      }
      if (agg === MemorySaverModeAggressiveness.AGGRESSIVE) {
        this.architecturePreset_ = 'ultra';
      } else if (agg === MemorySaverModeAggressiveness.MEDIUM) {
        this.architecturePreset_ = 'balanced';
      } else {
        this.architecturePreset_ = 'low';
      }
    } catch (_e) {
      // Prefs may not be ready yet.
    }
  }

  private onArchitectureChanged_(e: CustomEvent<{value: string}>) {
    const preset = e.detail.value;
    this.architecturePreset_ = preset;
    if (preset === 'balanced') {
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.state',
          MemorySaverModeState.ENABLED);
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.aggressiveness',
          MemorySaverModeAggressiveness.MEDIUM);
      this.setPrefValue(
          'performance_tuning.discard_ring_treatment.enabled', false);
    } else if (preset === 'low') {
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.state',
          MemorySaverModeState.ENABLED);
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.aggressiveness',
          MemorySaverModeAggressiveness.AGGRESSIVE);
      this.setPrefValue(
          'performance_tuning.discard_ring_treatment.enabled', true);
    } else {
      // ultra
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.state',
          MemorySaverModeState.ENABLED);
      this.setPrefValue(
          'performance_tuning.high_efficiency_mode.aggressiveness',
          MemorySaverModeAggressiveness.AGGRESSIVE);
      this.setPrefValue(
          'performance_tuning.discard_ring_treatment.enabled', true);
    }
  }

  private async refreshTabs_() {
    try {
      const rows = await sendWithPromise('getTabResourceStats') as Array<{
        id: number,
        title: string,
        url: string,
        memoryKb: number,
        cpu: number,
        discarded: boolean,
        active: boolean,
      }>;
      this.tabs_ = (rows || []).map(r => {
        const isHibernated = !!r.discarded;
        return {
          id: r.id,
          title: r.title || '(untitled)',
          url: r.url || '',
          memoryKb: r.memoryKb || 0,
          memoryLabel: this.formatMb_(r.memoryKb || 0),
          cpu: r.cpu || 0,
          cpuLabel: `${(r.cpu || 0).toFixed(1)}%`,
          stateLabel: isHibernated ? 'Hibernated' :
              (r.active ? 'Active' : 'Background'),
          stateClass: isHibernated ? 'hibernated' : '',
          canHibernate: !isHibernated && !r.active,
          isHibernated,
        } as TabResourceRow;
      });
    } catch (e) {
      this.hibernateStatus_ = 'Could not read tab stats (handler missing?)';
    }
  }

  private formatMb_(kb: number): string {
    if (!kb || kb < 0) {
      return '—';
    }
    const mb = kb / 1024;
    return mb >= 10 ? `${Math.round(mb)} MB` : `${mb.toFixed(1)} MB`;
  }

  private onRefreshTabs_() {
    this.refreshTabs_();
    this.hibernateStatus_ = 'List refreshed';
  }

  private async onHibernateInactive_() {
    try {
      const n = await sendWithPromise('hibernateInactiveTabs') as number;
      this.hibernateStatus_ = `Hibernated ${n} inactive tab(s)`;
      this.refreshTabs_();
    } catch (_e) {
      this.hibernateStatus_ = 'Hibernate failed';
    }
  }

  private async onHibernateOne_(e: Event) {
    const model = (e as unknown as {model: {item: TabResourceRow}}).model;
    const id = model?.item?.id;
    if (id == null) {
      return;
    }
    try {
      await sendWithPromise('hibernateTab', id);
      this.hibernateStatus_ = `Hibernated tab #${id}`;
      this.refreshTabs_();
    } catch (_e) {
      this.hibernateStatus_ = 'Could not hibernate that tab';
    }
  }

  private async onReloadOne_(e: Event) {
    const model = (e as unknown as {model: {item: TabResourceRow}}).model;
    const id = model?.item?.id;
    if (id == null) {
      return;
    }
    try {
      await sendWithPromise('reloadTab', id);
      this.hibernateStatus_ = `Reloaded tab #${id}`;
      this.refreshTabs_();
    } catch (_e) {
      this.hibernateStatus_ = 'Could not reload that tab';
    }
  }

  private onOpenDiscards_() {
    OpenWindowProxyImpl.getInstance().openUrl('chrome://discards');
  }

  private onOpenTaskManager_() {
    chrome.send('openTaskManager');
  }

  searchContents() {
    return Promise.resolve(
        {canceled: false, matchCount: 0, wasClearSearch: true});
  }
}

declare global {
  interface HTMLElementTagNameMap {
    'settings-memory-tools-page': SettingsMemoryToolsPageElement;
  }
}

customElements.define(
    SettingsMemoryToolsPageElement.is, SettingsMemoryToolsPageElement);
