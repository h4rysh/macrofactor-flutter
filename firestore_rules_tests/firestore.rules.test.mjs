import { readFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  deleteDoc,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '../firestore.rules'), 'utf8');

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-sique-test',
    firestore: {
      rules,
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

function aliceDb() {
  return testEnv.authenticatedContext('alice').firestore();
}

function bobDb() {
  return testEnv.authenticatedContext('bob').firestore();
}

function unauthDb() {
  return testEnv.unauthenticatedContext().firestore();
}

describe('Sique Firestore Security Rules', () => {
  it('denies unauthenticated reads and writes and arbitrary top-level paths', async () => {
    await assertFails(getDoc(doc(unauthDb(), 'users/alice')));
    await assertFails(setDoc(doc(unauthDb(), 'users/alice'), { onboardingCompleted: true }));
    await assertFails(getDoc(doc(aliceDb(), 'secrets/doc1')));
    await assertFails(setDoc(doc(aliceDb(), 'secrets/doc1'), { x: 1 }));
  });

  it('denies cross-tenant reads, writes, and deletes', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/bob'), { onboardingCompleted: true });
      await setDoc(doc(ctx.firestore(), 'users/bob/weight_logs/2026-12-26'), { weightKg: 72 });
    });

    await assertFails(getDoc(doc(aliceDb(), 'users/bob')));
    await assertFails(setDoc(doc(aliceDb(), 'users/bob'), { onboardingCompleted: false }));
    await assertFails(deleteDoc(doc(aliceDb(), 'users/bob')));
    await assertFails(getDoc(doc(aliceDb(), 'users/bob/weight_logs/2026-12-26')));
    await assertFails(setDoc(doc(bobDb(), 'users/alice/weight_logs/2026-12-26'), { weightKg: 70 }));
  });

  it('validates users/{uid} root document allow-list and types', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice'), {
        onboardingCompleted: true,
        settings: { theme_mode: 'dark' },
        updatedAt: '2026-12-26T00:00:00Z',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice'), {
        onboardingCompleted: true,
        unexpectedKey: 'blocked',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice'), {
        onboardingCompleted: 'not-a-bool',
      }),
    );
  });

  it('validates daily_logs date format and bounds', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/daily_logs/2026-12-26'), {
        date: '2026-12-26',
        foodLogs: [],
        waterLogs: [],
        steps: 8500,
        dayComplete: true,
        dayNote: 'Steady day',
        updatedAt: '2026-12-26T00:00:00Z',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/daily_logs/bad-date'), { steps: 100 }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/daily_logs/2026-12-26'), {
        date: '2026-12-25',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/daily_logs/2026-12-26'), {
        steps: -5,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/daily_logs/2026-12-26'), {
        foodLogs: new Array(201).fill({ id: 1 }),
      }),
    );
  });

  it('validates weight_logs bounds and date match', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/weight_logs/2026-12-26'), {
        date: '2026-12-26',
        weightKg: 70.5,
        source: 'manual',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/weight_logs/2026-12-26'), {
        weightKg: 10,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/weight_logs/2026-12-26'), {
        weightKg: 500,
      }),
    );
  });

  it('validates micro_goals document ID and positive target', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/micro_goals/1'), {
        nutrientId: 1,
        target: 25,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/micro_goals/2'), {
        nutrientId: 1,
        target: 25,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/micro_goals/1'), {
        nutrientId: 1,
        target: 0,
      }),
    );
  });

  it('validates body_measurements ownership and physiological bounds', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/body_measurements/bm_1'), {
        id: 'bm_1',
        user_id: 'alice',
        date: '2026-12-26',
        waist_cm: 80,
        body_fat_pct: 18,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/body_measurements/bm_2'), {
        id: 'bm_2',
        user_id: 'default_user',
        date: '2026-12-26',
        waist_cm: 80,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/body_measurements/bm_3'), {
        id: 'bm_3',
        user_id: 'alice',
        date: '2026-12-26',
        body_fat_pct: 95,
      }),
    );
  });

  it('validates check_ins calorie bounds and string size caps', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/check_ins/ci_1'), {
        id: 'ci_1',
        previousCalories: 2000,
        recommendedCalories: 1900,
        expenditureKcal: 2400,
        statusNote: 'On track',
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/check_ins/ci_2'), {
        id: 'ci_2',
        recommendedCalories: 100,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/check_ins/ci_3'), {
        id: 'ci_3',
        statusNote: 'x'.repeat(5000),
      }),
    );
  });

  it('validates weekly_challenges ownership and target_value bounds', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/weekly_challenges/ch_1'), {
        id: 'ch_1',
        user_id: 'alice',
        title: 'Protein Anchor',
        description: 'Hit target 4 days.',
        target_value: 4,
        current_value: 1,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/weekly_challenges/ch_2'), {
        id: 'ch_2',
        user_id: 'default_user',
        target_value: 4,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/weekly_challenges/ch_3'), {
        id: 'ch_3',
        user_id: 'alice',
        target_value: 0,
      }),
    );
  });

  it('validates custom_recipes, custom_foods, and repeat_items constraints', async () => {
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/custom_recipes/rec_1'), {
        id: 'rec_1',
        user_id: 'alice',
        name: 'Dal Tadka',
        servings: 2,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/custom_recipes/rec_2'), {
        id: 'rec_2',
        user_id: 'alice',
        name: 'Bad Recipe',
        servings: 0,
      }),
    );

    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/custom_foods/custom_-1'), {
        id: -1,
        name: 'Homemade Paneer',
        caloriesPer100g: 265,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/custom_foods/custom_-2'), {
        id: -2,
        name: 'Impossible Food',
        caloriesPer100g: 1500,
      }),
    );

    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/repeat_items/rep_1'), {
        id: 'rep_1',
        user_id: 'alice',
        food_name: 'Filter Coffee',
        calories: 90,
        hour: 8,
        active_days_mask: 127,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/repeat_items/rep_2'), {
        id: 'rep_2',
        user_id: 'alice',
        food_name: 'Bad Hour',
        calories: 90,
        hour: 25,
        active_days_mask: 127,
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'users/alice/repeat_items/rep_3'), {
        id: 'rep_3',
        user_id: 'alice',
        food_name: 'Bad Mask',
        calories: 90,
        hour: 8,
        active_days_mask: 999,
      }),
    );
  });
});
