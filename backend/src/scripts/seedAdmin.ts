import { UserRole } from '@prisma/client';
import dotenv from 'dotenv';
import { z } from 'zod';
import { prisma } from '../config/prisma';
import { hashPassword } from '../utils/password';

dotenv.config();

const seedAdminEnvSchema = z.object({
  SEED_ADMIN_EMAIL: z
    .string()
    .trim()
    .toLowerCase()
    .pipe(z.email('SEED_ADMIN_EMAIL must be a valid email address')),
  SEED_ADMIN_PASSWORD: z
    .string()
    .min(8, 'SEED_ADMIN_PASSWORD must be at least 8 characters long')
    .max(128, 'SEED_ADMIN_PASSWORD must not exceed 128 characters'),
  SEED_ADMIN_NAME: z
    .string()
    .trim()
    .min(2, 'SEED_ADMIN_NAME must be at least 2 characters')
    .max(120)
    .default('System Administrator'),
  SEED_ADMIN_PHONE: z
    .string()
    .trim()
    .min(6)
    .max(30)
    .optional(),
});

async function seedAdmin(): Promise<void> {
  const parsed = seedAdminEnvSchema.safeParse({
    SEED_ADMIN_EMAIL: process.env.SEED_ADMIN_EMAIL,
    SEED_ADMIN_PASSWORD: process.env.SEED_ADMIN_PASSWORD,
    SEED_ADMIN_NAME: process.env.SEED_ADMIN_NAME || 'System Administrator',
    SEED_ADMIN_PHONE: process.env.SEED_ADMIN_PHONE || undefined,
  });

  if (!parsed.success) {
    console.error('[seed:admin] Invalid environment configuration:');
    for (const issue of parsed.error.issues) {
      console.error(` - ${issue.path.join('.')}: ${issue.message}`);
    }
    process.exitCode = 1;
    return;
  }

  const { SEED_ADMIN_EMAIL, SEED_ADMIN_PASSWORD, SEED_ADMIN_NAME, SEED_ADMIN_PHONE } =
    parsed.data;

  const existing = await prisma.user.findFirst({
    where: {
      OR: [{ email: SEED_ADMIN_EMAIL }, { role: UserRole.ADMIN }],
    },
    select: {
      id: true,
      role: true,
    },
  });

  if (existing) {
    console.info(
      `[seed:admin] Admin bootstrap skipped: existing user (${existing.id}, role=${existing.role}) already present.`
    );
    return;
  }

  const passwordHash = await hashPassword(SEED_ADMIN_PASSWORD);

  const created = await prisma.user.create({
    data: {
      email: SEED_ADMIN_EMAIL,
      passwordHash,
      fullName: SEED_ADMIN_NAME,
      phone: SEED_ADMIN_PHONE ?? null,
      role: UserRole.ADMIN,
      isActive: true,
    },
    select: {
      id: true,
      role: true,
      createdAt: true,
    },
  });

  console.info(
    `[seed:admin] Initial admin user created (id=${created.id}, role=${created.role}).`
  );
}

seedAdmin()
  .catch((error: unknown) => {
    const message = error instanceof Error ? error.message : 'Unknown error';
    console.error(`[seed:admin] Failed: ${message}`);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
