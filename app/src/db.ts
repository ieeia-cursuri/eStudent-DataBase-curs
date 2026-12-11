// Conexiunea la baza de date, folosita de toate exemplele capitolului 21.
// Adresa bazei vine din variabila de mediu DATABASE_URL (fisierul .env),
// niciodata scrisa direct in cod.
import 'dotenv/config';
import pg from 'pg';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../generated/prisma/client';

export function adresaBazei(): string {
  const url = process.env.DATABASE_URL;
  if (!url) {
    throw new Error('Lipsește variabila DATABASE_URL. Copiază .env.example ca .env și verifică adresa.');
  }
  return url;
}

// 21.2: bazinul de conexiuni (connection pool) al driverului pg
export function creeazaPool(): pg.Pool {
  return new pg.Pool({ connectionString: adresaBazei(), max: 5 });
}

// 21.3: clientul Prisma; in Prisma 7 conexiunea o face un adaptor (driver adapter),
// aici @prisma/adapter-pg, care foloseste tot driverul pg.
// Cu afiseazaSql = true, Prisma afiseaza fiecare comanda SQL trimisa serverului.
export function creeazaPrisma(afiseazaSql = false): PrismaClient {
  const adapter = new PrismaPg({ connectionString: adresaBazei() });
  return new PrismaClient({
    adapter,
    log: afiseazaSql ? [{ emit: 'stdout', level: 'query' }] : [],
  });
}
