import { Category } from '../../../models/Models';

export interface HomeCategory {
  category: Category;
  imageKey?: string;
}

export interface HomeActivity {
  id: string;
  title: string;
  description: string;
  categoryId: string;
  imageKey?: string;
}
