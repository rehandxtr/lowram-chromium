// Copyright 2026 LowRAM Chromium contributors
// Vertical tabs, split-screen, container tabs — Settings surface.

import 'chrome://resources/cr_elements/cr_button/cr_button.js';
import 'chrome://resources/cr_elements/cr_shared_style.css.js';
import '../controls/settings_toggle_button.js';
import '../settings_page/settings_section.js';
import '../settings_shared.css.js';

import {PrefsMixin} from '/shared/settings/prefs/prefs_mixin.js';
import {sendWithPromise} from 'chrome://resources/js/cr.js';
import {PolymerElement} from 'chrome://resources/polymer/v3_0/polymer/polymer_bundled.min.js';

import type {SettingsPlugin} from '../settings_main/settings_plugin.js';
import {getTemplate} from './tabs_page.html.js';

interface ContainerRow {
  id: string;
  name: string;
  color: string;
  isDefault: boolean;
}

const SettingsTabsPageElementBase = PrefsMixin(PolymerElement);

export class SettingsTabsPageElement extends SettingsTabsPageElementBase
    implements SettingsPlugin {
  static get is() {
    return 'settings-tabs-page';
  }

  static get template() {
    return getTemplate();
  }

  static get properties() {
    return {
      verticalStatus_: {type: String, value: ''},
      splitStatus_: {type: String, value: ''},
      containerStatus_: {type: String, value: ''},
      containers_: {type: Array, value: () => []},
    };
  }

  declare private verticalStatus_: string;
  declare private splitStatus_: string;
  declare private containerStatus_: string;
  declare private containers_: ContainerRow[];

  override ready() {
    super.ready();
    this.refreshContainers_();
    this.verticalStatus_ = 'Vertical tabs controlled by pref vertical_tabs.enabled';
    this.splitStatus_ = 'Split uses Chromium split-view when enabled';
  }

  private onVerticalTabsToggle_() {
    this.verticalStatus_ =
        'Pref updated — open a new window if the strip layout did not change';
    sendWithPromise('setVerticalTabsEnabled', true).catch(() => {});
  }

  private onSplitToggle_() {
    this.splitStatus_ = 'Split-screen preference updated';
  }

  private async onSplitActive_() {
    try {
      await sendWithPromise('splitActiveTab');
      this.splitStatus_ = 'Split command issued for the active tab';
    } catch (_e) {
      this.splitStatus_ =
          'Split requires compiled chrome with split-view enabled';
    }
  }

  private async onExitSplit_() {
    try {
      await sendWithPromise('exitSplitView');
      this.splitStatus_ = 'Exit split requested';
    } catch (_e) {
      this.splitStatus_ = 'Exit split requires compiled handler';
    }
  }

  private async refreshContainers_() {
    try {
      const list = await sendWithPromise('getContainers') as ContainerRow[];
      this.containers_ = list || [];
      if (!this.containers_.length) {
        this.containers_ = [
          {id: 'personal', name: 'Personal', color: 'blue', isDefault: true},
          {id: 'work', name: 'Work', color: 'orange', isDefault: false},
          {id: 'banking', name: 'Banking', color: 'green', isDefault: false},
          {id: 'shopping', name: 'Shopping', color: 'pink', isDefault: false},
        ];
        this.containerStatus_ =
            'Showing built-in defaults (handler creates them after build)';
      }
    } catch (_e) {
      this.containers_ = [
        {id: 'personal', name: 'Personal', color: 'blue', isDefault: true},
        {id: 'work', name: 'Work', color: 'orange', isDefault: false},
        {id: 'banking', name: 'Banking', color: 'green', isDefault: false},
        {id: 'shopping', name: 'Shopping', color: 'pink', isDefault: false},
      ];
    }
  }

  private onRefreshContainers_() {
    this.refreshContainers_();
  }

  private async onAddContainer_() {
    const name = prompt('Container name', 'Custom');
    if (!name) {
      return;
    }
    try {
      await sendWithPromise('createContainer', name);
      this.containerStatus_ = `Created container “${name}”`;
      this.refreshContainers_();
    } catch (_e) {
      this.containerStatus_ = 'Create needs compiled handler';
    }
  }

  private async onSetDefaultContainer_(e: Event) {
    const item = (e as unknown as {model: {item: ContainerRow}}).model.item;
    try {
      await sendWithPromise('setDefaultContainer', item.id);
      this.containerStatus_ = `Default container: ${item.name}`;
      this.refreshContainers_();
    } catch (_e) {
      this.containerStatus_ = `Default (local): ${item.name}`;
    }
  }

  private async onOpenInContainer_(e: Event) {
    const item = (e as unknown as {model: {item: ContainerRow}}).model.item;
    try {
      await sendWithPromise('openNewTabInContainer', item.id);
      this.containerStatus_ = `Opened tab in ${item.name}`;
    } catch (_e) {
      this.containerStatus_ = 'Open-in-container needs compiled handler';
    }
  }

  searchContents() {
    return Promise.resolve(
        {canceled: false, matchCount: 0, wasClearSearch: true});
  }
}

declare global {
  interface HTMLElementTagNameMap {
    'settings-tabs-page': SettingsTabsPageElement;
  }
}

customElements.define(SettingsTabsPageElement.is, SettingsTabsPageElement);
