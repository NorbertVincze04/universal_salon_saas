import { Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { TenantService } from '../../../core/services/tenant.service';

// Branded two-column frame for the sign-in, register and password reset
// pages: the salon's image, name and highlights on the left, the form
// (projected content) on the right. Collapses to the form alone on mobile.
@Component({
  selector: 'app-auth-shell',
  standalone: true,
  imports: [RouterLink],
  templateUrl: './auth-shell.component.html',
  styleUrl: './auth-shell.component.css',
})
export class AuthShellComponent {
  private readonly tenantService = inject(TenantService);

  protected readonly year = new Date().getFullYear();

  protected readonly salonName = computed(
    () => this.tenantService.config()?.name?.trim() || 'Welcome',
  );

  protected readonly logoUrl = computed(
    () => this.tenantService.config()?.logoUrl?.trim() || '',
  );

  protected readonly monogram = computed(() =>
    this.salonName()
      .split(/\s+/)
      .filter(Boolean)
      .slice(0, 2)
      .map((word) => word.charAt(0).toUpperCase())
      .join(''),
  );

  protected readonly imageUrl = computed(() => {
    const config = this.tenantService.config();
    return (
      config?.heroSection?.backgroundImageUrl?.trim() ||
      config?.aboutUs?.imageUrl?.trim() ||
      ''
    );
  });

  protected readonly tagline = computed(() => {
    const config = this.tenantService.config();
    return config?.aboutUs?.title?.trim() || config?.heroSection?.title?.trim() || '';
  });

  protected readonly highlights = computed(
    () => this.tenantService.config()?.aboutUs?.highlights?.slice(0, 3) ?? [],
  );
}
