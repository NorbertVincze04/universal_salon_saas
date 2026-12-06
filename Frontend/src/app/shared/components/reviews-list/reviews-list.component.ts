import { Component, EventEmitter, Input, Output } from '@angular/core';
import { TenantReviewItem } from '../../../core/models/tenant.model';
import { ActionButtonComponent } from '../action-button/action-button.component';

/**
 * Presentational component: renders the grid of client reviews (or an empty
 * state when there are none yet). It receives the already-combined list of
 * tenant-seeded + visitor-submitted reviews from its parent
 * (ClientSiteReviewsComponent) and never fetches or stores data itself.
 * When the visitor wants to add a review, it asks the parent via `writeReview`.
 */
@Component({
  selector: 'app-reviews-list',
  standalone: true,
  imports: [ActionButtonComponent],
  templateUrl: './reviews-list.component.html',
  styleUrl: './reviews-list.component.css',
})
export class ReviewsListComponent {
  // Reviews to display, already ordered by the parent (newest visitor reviews first).
  @Input() reviews: TenantReviewItem[] = [];
  @Input() emptyMessage =
    'No reviews yet. Be the first to share your experience!';
  @Input() showWriteAction = true;

  // "2026-12-04" -> "Dec 4, 2026". Falls back to the raw value if unparsable.
  protected formatDate(value: string): string {
    const dayOnly = /^\d{4}-\d{2}-\d{2}$/.test(value);
    const date = new Date(dayOnly ? `${value}T00:00:00Z` : value);
    if (Number.isNaN(date.getTime())) {
      return value;
    }
    return date.toLocaleDateString('en-US', {
      month: 'short',
      day: 'numeric',
      year: 'numeric',
      ...(dayOnly ? { timeZone: 'UTC' } : {}),
    });
  }

  // Fired when the visitor clicks "Write First Review" in the empty state.
  // The parent listens to this to open the review form modal.
  @Output() writeReview = new EventEmitter<void>();

  // Used by the template to draw 5 star icons per review without repeating literals.
  protected readonly starIndexes = [1, 2, 3, 4, 5];
}
