// Copyright 2026 LowRAM Chromium contributors
// Workspaces session manager + instant restore + multi-profile helpers.

import 'chrome://resources/cr_elements/cr_button/cr_button.js';
import 'chrome://resources/cr_elements/cr_shared_style.css.js';
import '../controls/settings_toggle_button.js';
import '../settings_page/settings_section.js';
import '../settings_shared.css.js';

import {PrefsMixin} from '/shared/settings/prefs/prefs_mixin.js';
import {sendWithPromise} from 'chrome://resources/js/cr.js';
import {PolymerElement} from 'chrome://resources/polymer/v3_0/polymer/polymer_bundled.min.js';

import type {SettingsPlugin} from '../settings_main/settings_plugin.js';

import {getTemplate} from './workspaces_page.html.js';

// session.restore_on_startup: 1 = continue last session
const RESTORE_LAST = 1;

interface WorkspaceView {
  id: string;
  name: string;
  space: string;
  spaceLabel: string;
  tabCount: number;
  urlPreview: string;
  profileName: string;
  activeClass: string;
}

interface ProfileView {
  name: string;
  path: string;
  isActive: boolean;
}

const SPACE_LABELS: Record<string, string> = {
  fe: 'Frontend',
  be: 'Backend',
  research: 'Research',
  custom: 'Custom',
};

const SettingsWorkspacesPageElementBase = PrefsMixin(PolymerElement);

export class SettingsWorkspacesPageElement extends
    SettingsWorkspacesPageElementBase implements SettingsPlugin {
  static get is() {
    return 'settings-workspaces-page';
  }

  static get template() {
    return getTemplate();
  }

  static get properties() {
    return {
      workspaces_: {type: Array, value: () => []},
      profiles_: {type: Array, value: () => []},
      activeWorkspaceId_: {type: String, value: ''},
      restoreStatus_: {type: String, value: ''},
      workspaceStatus_: {type: String, value: 'Ready'},
    };
  }

  declare private workspaces_: WorkspaceView[];
  declare private profiles_: ProfileView[];
  declare private activeWorkspaceId_: string;
  declare private restoreStatus_: string;
  declare private workspaceStatus_: string;

  override ready() {
    super.ready();
    this.ensureInstantRestore_();
    this.refreshAll_();
  }

  private async refreshAll_() {
    await Promise.all([this.refreshWorkspaces_(), this.refreshProfiles_()]);
  }

  private ensureInstantRestore_() {
    try {
      // Continue where you left off
      this.setPrefValue('session.restore_on_startup', RESTORE_LAST);
      this.setPrefValue('lowram.instant_restore_enabled', true);
      this.restoreStatus_ =
          'Instant restore ON — last session restores after crash/restart';
    } catch (_e) {
      this.restoreStatus_ =
          'Could not set restore pref yet (available after build)';
    }
  }

  private onInstantRestoreToggle_() {
    this.onApplyInstantRestore_();
  }

  private onApplyInstantRestore_() {
    let enabled = true;
    try {
      enabled = !!this.getPref('lowram.instant_restore_enabled').value;
    } catch (_e) {
      enabled = true;
    }
    if (enabled) {
      this.setPrefValue('session.restore_on_startup', RESTORE_LAST);
      this.restoreStatus_ =
          'Instant restore ON — session.restore_on_startup = Continue';
    } else {
      // New tab page only
      this.setPrefValue('session.restore_on_startup', 5);
      this.restoreStatus_ = 'Instant restore OFF — opens New Tab on startup';
    }
    // Best-effort backend confirm
    sendWithPromise('setInstantRestore', enabled).then(() => {
      this.workspaceStatus_ = 'Restore preference applied';
    }).catch(() => {
      // Prefs path still works without custom handler
    });
  }

  private async refreshWorkspaces_() {
    try {
      const data = await sendWithPromise('getWorkspaces') as {
        activeId: string,
        workspaces: Array<{
          id: string,
          name: string,
          space: string,
          urls: string[],
          profileName?: string,
        }>,
      };
      this.activeWorkspaceId_ = data.activeId || '';
      this.workspaces_ = (data.workspaces || []).map(w => {
        const urls = w.urls || [];
        return {
          id: w.id,
          name: w.name,
          space: w.space || 'custom',
          spaceLabel: SPACE_LABELS[w.space] || 'Custom',
          tabCount: urls.length,
          urlPreview: urls.slice(0, 3).join(' · ') +
              (urls.length > 3 ? ` · +${urls.length - 3} more` : ''),
          profileName: w.profileName || '',
          activeClass: w.id === this.activeWorkspaceId_ ? 'active' : '',
        } as WorkspaceView;
      });
      if (!this.workspaces_.length) {
        this.workspaceStatus_ =
            'Defaults will appear after first handler init (post-build)';
      }
    } catch (_e) {
      // Offline fallback defaults for UI preview without handler
      this.workspaces_ = [
        {
          id: 'fe',
          name: 'Frontend',
          space: 'fe',
          spaceLabel: 'Frontend',
          tabCount: 0,
          urlPreview: 'No saved session yet',
          profileName: 'FE',
          activeClass: 'active',
        },
        {
          id: 'be',
          name: 'Backend',
          space: 'be',
          spaceLabel: 'Backend',
          tabCount: 0,
          urlPreview: 'No saved session yet',
          profileName: 'BE',
          activeClass: '',
        },
        {
          id: 'research',
          name: 'Research',
          space: 'research',
          spaceLabel: 'Research',
          tabCount: 0,
          urlPreview: 'No saved session yet',
          profileName: 'Research',
          activeClass: '',
        },
      ];
      this.activeWorkspaceId_ = 'fe';
      this.workspaceStatus_ =
          'Showing default spaces (handler not linked — needs compile)';
    }
  }

  private async refreshProfiles_() {
    try {
      const list = await sendWithPromise('getProfiles') as Array<{
        name: string,
        path: string,
        isActive: boolean,
      }>;
      this.profiles_ = list || [];
    } catch (_e) {
      this.profiles_ = [];
    }
  }

  private onRefreshWorkspaces_() {
    this.refreshWorkspaces_();
    this.workspaceStatus_ = 'Workspaces refreshed';
  }

  private onRefreshProfiles_() {
    this.refreshProfiles_();
  }

  private async onOpenProfilePicker_() {
    try {
      await sendWithPromise('openProfilePicker');
      this.workspaceStatus_ = 'Opened profile manager';
    } catch (_e) {
      this.workspaceStatus_ =
          'Open profile manager from the avatar menu (handler needs build)';
    }
  }

  private async onSaveActiveWorkspace_() {
    try {
      const id = this.activeWorkspaceId_ || 'fe';
      await sendWithPromise('saveWorkspaceFromTabs', id);
      this.workspaceStatus_ = `Saved current tabs into workspace ${id}`;
      this.refreshWorkspaces_();
    } catch (_e) {
      this.workspaceStatus_ = 'Save failed (needs compiled handler)';
    }
  }

  private async onSaveToWorkspace_(e: Event) {
    const item = (e as unknown as {model: {item: WorkspaceView}}).model.item;
    try {
      await sendWithPromise('saveWorkspaceFromTabs', item.id);
      this.workspaceStatus_ = `Saved current tabs to “${item.name}”`;
      this.refreshWorkspaces_();
    } catch (_e) {
      this.workspaceStatus_ = 'Save failed (needs compiled handler)';
    }
  }

  private async onActivateWorkspace_(e: Event) {
    const item = (e as unknown as {model: {item: WorkspaceView}}).model.item;
    try {
      await sendWithPromise('activateWorkspace', item.id);
      this.activeWorkspaceId_ = item.id;
      this.workspaceStatus_ = `Active workspace: ${item.name}`;
      this.refreshWorkspaces_();
    } catch (_e) {
      this.workspaceStatus_ = `Selected ${item.name} (local only until build)`;
      this.activeWorkspaceId_ = item.id;
      this.workspaces_ = this.workspaces_.map(
          w => ({
            ...w,
            activeClass: w.id === item.id ? 'active' : '',
          }));
    }
  }

  private async onRestoreWorkspace_(e: Event) {
    const item = (e as unknown as {model: {item: WorkspaceView}}).model.item;
    try {
      const n = await sendWithPromise('restoreWorkspace', item.id) as number;
      this.workspaceStatus_ = `Restored ${n} tab(s) from “${item.name}”`;
    } catch (_e) {
      this.workspaceStatus_ = 'Restore failed (needs compiled handler)';
    }
  }

  private async onAddCustomWorkspace_() {
    const name = prompt('New workspace name', 'Custom space');
    if (!name) {
      return;
    }
    try {
      await sendWithPromise('createWorkspace', name, 'custom');
      this.workspaceStatus_ = `Created workspace “${name}”`;
      this.refreshWorkspaces_();
    } catch (_e) {
      this.workspaceStatus_ = 'Create failed (needs compiled handler)';
    }
  }

  searchContents() {
    return Promise.resolve(
        {canceled: false, matchCount: 0, wasClearSearch: true});
  }
}

declare global {
  interface HTMLElementTagNameMap {
    'settings-workspaces-page': SettingsWorkspacesPageElement;
  }
}

customElements.define(
    SettingsWorkspacesPageElement.is, SettingsWorkspacesPageElement);
