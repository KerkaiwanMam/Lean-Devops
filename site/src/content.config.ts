import { defineCollection } from 'astro:content';
import { glob } from 'astro/loaders';
import { docs } from './lib/data.mjs';

export const collections = {
  lessons: defineCollection({ loader: glob({ pattern: '**/*.md', base: '../lessons' }) }),
  docs: defineCollection({
    loader: glob({
      pattern: Object.keys(docs),
      base: '..',
      generateId: ({ entry }) => (docs as Record<string, string>)[entry],
    }),
  }),
};
