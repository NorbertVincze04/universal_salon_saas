import { Component, Input, inject } from '@angular/core';
import { Router } from '@angular/router';
import {
  TenantHeroLayout,
  TenantHeroSection,
  TenantProfileGalleryItem,
} from '../../../core/models/tenant.model';
import { ActionButtonComponent } from '../action-button/action-button.component';
import { slugify } from '../../../core/utils/slug.utils';

@Component({
  selector: 'app-profile-gallery',
  standalone: true,
  imports: [ActionButtonComponent],
  templateUrl: './profile-gallery.component.html',
  styleUrl: './profile-gallery.component.css',
})
export class ProfileGalleryComponent {
  private readonly router = inject(Router);
  @Input({ required: true }) content!: TenantHeroSection;
  @Input({ required: true }) layout!: TenantHeroLayout;

  protected hasGallery(): boolean {
    return (this.content.profileGallery?.length || 0) > 0;
  }

  protected trackByName(_: number, item: TenantProfileGalleryItem): string {
    return item.name;
  }

  // "Andrei Muresan" -> "AM"; used when a barber has no profile photo.
  protected initials(name: string | undefined): string {
    const parts = (name || '?').trim().split(/\s+/).filter(Boolean);
    const letters =
      parts.length > 1
        ? parts[0].charAt(0) + parts[parts.length - 1].charAt(0)
        : (parts[0] || '?').charAt(0);
    return letters.toUpperCase();
  }

  protected onProfileClick(profile: TenantProfileGalleryItem): void {
    void this.router.navigate(['/book', slugify(profile.name)]);
  }

  protected onCtaClick(): void {
    const target = this.content.ctaLink || '/services';
    if (target.startsWith('http')) {
      window.open(target, '_blank', 'noopener,noreferrer');
    } else {
      this.router.navigateByUrl(target);
    }
  }
}
