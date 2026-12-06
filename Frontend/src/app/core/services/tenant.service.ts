import { DOCUMENT, isPlatformBrowser } from '@angular/common';
import { HttpClient } from '@angular/common/http';
import {
  Injectable,
  PLATFORM_ID,
  computed,
  inject,
  signal,
} from '@angular/core';
import { Title } from '@angular/platform-browser';
import { Observable, catchError, map, tap } from 'rxjs';
import {
  TenantConfig,
  TenantPricingContent,
  TenantThemeMode,
} from '../models/tenant.model';
import { environment } from '../../../environments/environment';

// The least contrasting surface of each theme (--theme-surface-alt in
// styles.css). Brand text that is readable on these is readable everywhere.
const LIGHT_THEME_SURFACE = '#f1f5f9';
const DARK_THEME_SURFACE = '#1a2234';

// Tenant-agnostic fallback key: lets the pre-bootstrap inline script in
// index.html (and first-time visitors without a tenant-scoped choice yet)
// restore the user's last explicit theme choice before the tenant loads.
const GLOBAL_THEME_KEY = 'lastThemeMode';

@Injectable({ providedIn: 'root' })
export class TenantService {
  private readonly document = inject(DOCUMENT);
  private readonly title = inject(Title);
  private readonly isBrowser = isPlatformBrowser(inject(PLATFORM_ID));
  private readonly http = inject(HttpClient);
  private readonly _config = signal<TenantConfig | null>(null);
  private readonly _themeMode = signal<TenantThemeMode>('light');
  private activeTenantId: string | null = null;

  readonly config = this._config.asReadonly();
  readonly themeMode = this._themeMode.asReadonly();
  readonly isDarkMode = computed(() => this._themeMode() === 'dark');

  loadForDomain(domain: string): Observable<void> {
    return this.http
      .get<{
        success: boolean;
        payload: TenantConfig;
      }>(`${environment.apiUrl}/tenant/config`, {
        headers: { 'X-Tenant-Domain': domain },
      })
      .pipe(
        map((response) => response.payload),
        catchError(() => this.http.get<TenantConfig>('tenants/default.json')),
        tap((config) => this.setTenant(config)),
        map(() => undefined),
      );
  }

  updatePricing(pricing: TenantPricingContent): Observable<TenantConfig> {
    return this.http
      .patch<{
        success: boolean;
        payload: TenantConfig;
      }>(`${environment.apiUrl}/tenant/pricing`, pricing, {
        headers: { 'X-Tenant-Slug': this.activeTenantId || 'default' },
      })
      .pipe(
        map((response) => response.payload),
        tap((config) => this.setTenant(config)),
      );
  }

  updateContent(content: Partial<TenantConfig>): Observable<TenantConfig> {
    return this.http
      .patch<{
        success: boolean;
        payload: TenantConfig;
      }>(`${environment.apiUrl}/tenant/content`, content, { headers: { 'X-Tenant-Slug': this.activeTenantId || 'default' } })
      .pipe(
        map((response) => response.payload),
        tap((config) => this.setTenant(config)),
      );
  }

  setTenant(config: TenantConfig): void {
    this._config.set(config);
    this.activeTenantId = config.tenantId;
    // Theme preference is shared by every page (auth pages included) and
    // survives login/logout: it's stored per tenant only, in localStorage.
    // Falls back to the tenant's configured default, then the browser's
    // prefers-color-scheme, if the user never picked a theme themselves.
    const savedMode = this.readSavedTheme(config.tenantId);
    this.applyThemeMode(
      savedMode ||
        config.style?.mode ||
        this.readBrowserPreference() ||
        undefined,
      false,
    );
    this.applyCssVariables(config);

    // Browser tab shows the salon name instead of the app's build name.
    if (config.name?.trim()) {
      this.title.setTitle(config.name.trim());
    }

    if (config.fontFamily) {
      this.loadGoogleFont(config.fontFamily);
    }
    if (config.fontFamilySecondary) {
      this.loadGoogleFont(config.fontFamilySecondary);
    }
  }

  private applyCssVariables(config: TenantConfig): void {
    const root = this.document.documentElement;
    const primary = config.primaryColor || '#111827';
    const secondary = config.secondaryColor || '#374151';

    root.style.setProperty('--tenant-primary', primary);
    root.style.setProperty('--tenant-secondary', secondary);
    root.style.setProperty(
      '--tenant-primary-contrast',
      this.getContrastColor(primary),
    );
    root.style.setProperty(
      '--tenant-secondary-contrast',
      this.getContrastColor(secondary),
    );

    // Brand colors used as *text* must stay readable: a light brand color
    // (gold, pastel) is too faint on white, a dark one too faint on the dark
    // theme. These are the brand colors nudged just enough to reach WCAG AA
    // (4.5:1) against each theme's surfaces; styles.css picks the right pair
    // per theme as --tenant-primary-text / --tenant-secondary-text.
    root.style.setProperty(
      '--tenant-primary-text-light',
      this.readableTextColor(primary, LIGHT_THEME_SURFACE, '#000000'),
    );
    root.style.setProperty(
      '--tenant-primary-text-dark',
      this.readableTextColor(primary, DARK_THEME_SURFACE, '#ffffff'),
    );
    root.style.setProperty(
      '--tenant-secondary-text-light',
      this.readableTextColor(secondary, LIGHT_THEME_SURFACE, '#000000'),
    );
    root.style.setProperty(
      '--tenant-secondary-text-dark',
      this.readableTextColor(secondary, DARK_THEME_SURFACE, '#ffffff'),
    );
    // Large display text (hero titles, prices) only needs 3:1, so it can keep
    // more of the original brand color.
    root.style.setProperty(
      '--tenant-primary-display-light',
      this.readableTextColor(primary, LIGHT_THEME_SURFACE, '#000000', 3),
    );
    root.style.setProperty(
      '--tenant-primary-display-dark',
      this.readableTextColor(primary, DARK_THEME_SURFACE, '#ffffff', 3),
    );

    if (config.fontFamily) {
      root.style.setProperty(
        '--tenant-font',
        `'${config.fontFamily}', sans-serif`,
      );
    }
    if (config.fontFamilySecondary) {
      root.style.setProperty(
        '--tenant-font-secondary',
        `'${config.fontFamilySecondary}', Georgia, serif`,
      );
    }
  }

  // Mixes `color` toward `towards` (black or white) in small steps until it
  // reaches `minRatio` contrast against `background` (4.5:1 = WCAG AA body
  // text, 3:1 = large text). Returns the original color when already readable.
  private readableTextColor(
    color: string,
    background: string,
    towards: string,
    minRatio = 4.5,
  ): string {
    const base = this.parseHex(color);
    const bg = this.parseHex(background);
    const target = this.parseHex(towards);
    if (!base || !bg || !target) return color;

    const bgLuminance = this.relativeLuminance(bg);
    for (let step = 0; step <= 20; step++) {
      const t = step / 20;
      const mixed = base.map((channel, i) =>
        Math.round(channel + (target[i] - channel) * t),
      ) as [number, number, number];
      const l1 = this.relativeLuminance(mixed);
      const ratio =
        (Math.max(l1, bgLuminance) + 0.05) / (Math.min(l1, bgLuminance) + 0.05);
      if (ratio >= minRatio) {
        return step === 0
          ? color
          : '#' + mixed.map((c) => c.toString(16).padStart(2, '0')).join('');
      }
    }
    return towards;
  }

  private parseHex(hexColor: string): [number, number, number] | null {
    let hex = hexColor.replace('#', '').trim();
    if (hex.length === 3) {
      hex = hex
        .split('')
        .map((c) => c + c)
        .join('');
    }
    if (!/^[0-9a-fA-F]{6}$/.test(hex)) return null;
    return [
      parseInt(hex.substring(0, 2), 16),
      parseInt(hex.substring(2, 4), 16),
      parseInt(hex.substring(4, 6), 16),
    ];
  }

  // WCAG relative luminance of an sRGB color.
  private relativeLuminance([r, g, b]: [number, number, number]): number {
    const [lr, lg, lb] = [r, g, b].map((c) => {
      const s = c / 255;
      return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
    });
    return 0.2126 * lr + 0.7152 * lg + 0.0722 * lb;
  }

  private getContrastColor(hexColor?: string): string {
    if (!hexColor) return '#ffffff';
    let hex = hexColor.replace('#', '').trim();
    if (hex.length === 3) {
      hex = hex
        .split('')
        .map((c) => c + c)
        .join('');
    }
    if (hex.length !== 6) return '#ffffff';
    const r = parseInt(hex.substring(0, 2), 16) || 0;
    const g = parseInt(hex.substring(2, 4), 16) || 0;
    const b = parseInt(hex.substring(4, 6), 16) || 0;
    const yiq = (r * 299 + g * 587 + b * 114) / 1000;
    return yiq >= 140 ? '#0f172a' : '#ffffff';
  }

  private loadGoogleFont(fontName: string): void {
    const id = `tenant-font-${fontName.replace(/\s+/g, '-').toLowerCase()}`;
    if (this.document.getElementById(id)) {
      return;
    }
    const link = this.document.createElement('link');
    link.id = id;
    link.rel = 'stylesheet';
    link.href = `https://fonts.googleapis.com/css2?family=${encodeURIComponent(fontName)}:wght@400;500;600;700&display=swap`;
    this.document.head.appendChild(link);
  }

  setThemeMode(mode?: TenantThemeMode): void {
    this.applyThemeMode(mode, true);
  }

  private applyThemeMode(
    mode: TenantThemeMode | undefined,
    persist: boolean,
  ): void {
    const normalizedMode: TenantThemeMode = mode === 'dark' ? 'dark' : 'light';
    this._themeMode.set(normalizedMode);
    this.document.documentElement.setAttribute('data-theme', normalizedMode);
    this.document.documentElement.style.colorScheme = normalizedMode;
    if (persist) {
      this.saveTheme(normalizedMode);
    }
  }

  private themeStorageKey(tenantId: string): string {
    return `themeMode:${tenantId}`;
  }

  private readSavedTheme(tenantId: string): TenantThemeMode | null {
    if (!this.isBrowser) return null;
    const saved =
      localStorage.getItem(this.themeStorageKey(tenantId)) ||
      localStorage.getItem(GLOBAL_THEME_KEY);
    return saved === 'dark' || saved === 'light' ? saved : null;
  }

  private readBrowserPreference(): TenantThemeMode | null {
    if (!this.isBrowser || !window.matchMedia) return null;
    return window.matchMedia('(prefers-color-scheme: dark)').matches
      ? 'dark'
      : null;
  }

  private saveTheme(mode: TenantThemeMode): void {
    if (!this.isBrowser) return;
    localStorage.setItem(GLOBAL_THEME_KEY, mode);
    if (this.activeTenantId) {
      localStorage.setItem(this.themeStorageKey(this.activeTenantId), mode);
    }
  }

  toggleThemeMode(): void {
    this.setThemeMode(this.isDarkMode() ? 'light' : 'dark');
  }
}
