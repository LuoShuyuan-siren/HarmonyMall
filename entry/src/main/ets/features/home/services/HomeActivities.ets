import { HomeActivity, HomeCategory } from '../models/HomeActivity';

// Local editorial configuration only: no discounts, sales counts or campaign deadlines.
// Images and destinations are resolved from the live catalog, not a duplicate product list.
const ACTIVITY_COPY: string[] = [
  '让日常，多一点从容。',
  '简单随行，装下生活所需。',
  '在细节里，找到生活的秩序。'
];

export function createHomeActivities(categories: HomeCategory[]): HomeActivity[] {
  const activities: HomeActivity[] = [];
  for (let index: number = 0; index < Math.min(categories.length, ACTIVITY_COPY.length); index++) {
    const item: HomeCategory = categories[index];
    activities.push({
      id: item.category.id,
      title: item.category.name + '精选',
      description: ACTIVITY_COPY[index],
      categoryId: item.category.id,
      imageKey: item.imageKey
    });
  }
  return activities;
}
