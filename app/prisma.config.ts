// Configurarea Prisma CLI (comenzile prisma db pull, prisma generate).
// Adresa bazei de date vine din variabila de mediu DATABASE_URL,
// citita din fisierul .env de pachetul dotenv.
import 'dotenv/config';
import { defineConfig } from 'prisma/config';

export default defineConfig({
  schema: 'prisma/schema.prisma',
  datasource: {
    // prisma generate nu are nevoie de baza de date; db pull da
    url: process.env.DATABASE_URL ?? '',
  },
});
