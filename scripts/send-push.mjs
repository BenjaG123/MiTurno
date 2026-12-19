#!/usr/bin/env node
// Script diario de notificaciones mineras para Web Push.
//
// Lee los suscriptores guardados en Supabase, calcula el aviso del día con las
// mismas reglas del Bloque F (hitos del ciclo con prioridad sobre la secuencia
// efectiva, frases motivacionales en días de trabajo sin hito) y envía el push
// con web-push. Las suscripciones caducadas (404/410) se eliminan de Supabase.
//
// Variables de entorno requeridas:
//   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT,
//   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
// Opcional:
//   SEND_TEST=true  -> envía un mensaje de prueba inmediato a cada suscriptor.

import webpush from 'web-push';

// --------------------------------------------------------------------------
// Catálogo del Bloque F (textos exactos; no cambiar sin actualizar las reglas)
// --------------------------------------------------------------------------

const QUOTES = [
  'Un día a la vez, lo importante es avanzar.',
  'El esfuerzo de hoy también construye tus días de descanso.',
  'Detrás de cada turno hay una familia esperando.',
  'La constancia hace la diferencia. ¡Vamos con todo!',
];

// `priority` menor gana cuando varios hitos caen el mismo día:
// Inicio > Último día > 2 días antes de subir > 2 días antes de la bajada > Mitad.
const MILESTONES = {
  workStart: {
    priority: 0,
    title: 'Inicio de jornada',
    message:
      '💪 ¡Comienza un nuevo turno! Mucho ánimo, energía y éxito en este ' +
      'nuevo ciclo. ¡Vamos con todo!',
  },
  workEnd: {
    priority: 1,
    title: 'Último día de turno',
    message:
      '🎉 ¡Al fin llegó el último día! Mucho ánimo para cerrar este turno. ' +
      '¡Pronto toca disfrutar el descanso junto a tu familia y amigos!',
  },
  twoDaysBeforeAscent: {
    priority: 2,
    title: 'Pronto vuelve el turno',
    message:
      '⏰ ¡Se acerca un nuevo turno! Recuerda organizar tus cosas, preparar ' +
      'tu equipaje y descansar. ¡Que tengas una excelente subida!',
  },
  twoDaysBeforeDescent: {
    priority: 3,
    title: 'Cerca de la bajada',
    message:
      '🏁 ¡Ya se acerca la bajada! ¿Tienes todo coordinado para cerrar tu ' +
      'turno y regresar tranquilo a casa?',
  },
  workMidpoint: {
    priority: 4,
    title: 'Mitad del turno',
    message:
      '🍊 ¡Se partió la naranja! Ya estamos en la mitad del turno. ' +
      '¡Ánimo, que cada día falta menos!',
  },
};

const DAY_MS = 24 * 60 * 60 * 1000;

// --------------------------------------------------------------------------
// Utilidades de fecha de calendario (días completos en UTC, sin horas)
// --------------------------------------------------------------------------

/** Convierte `YYYY-MM-DD` en una fecha UTC a medianoche. */
function parseDateKey(key) {
  const [year, month, day] = key.split('-').map(Number);
  return new Date(Date.UTC(year, month - 1, day));
}

/** Formatea una fecha UTC como `YYYY-MM-DD`. */
function formatDateKey(date) {
  return date.toISOString().slice(0, 10);
}

/** Devuelve una nueva fecha sumando [days] días de calendario. */
function addDays(date, days) {
  return new Date(date.getTime() + days * DAY_MS);
}

/** Diferencia en días de calendario entre [from] y [to]. */
function diffDays(from, to) {
  return Math.round((to.getTime() - from.getTime()) / DAY_MS);
}

/**
 * Fecha de hoy en America/Santiago, como día de calendario UTC.
 *
 * Se usa `Intl.DateTimeFormat` con la zona IANA para no depender de la zona
 * horaria del runner de GitHub Actions ni del cambio de hora.
 */
function todayInSantiago(now = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Santiago',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(now);
  const value = (type) => Number(parts.find((part) => part.type === type).value);
  return new Date(Date.UTC(value('year'), value('month') - 1, value('day')));
}

// --------------------------------------------------------------------------
// Reglas de turno (equivalen a ShiftPattern, ShiftCalculator y Bloque F)
// --------------------------------------------------------------------------

/** Valida y normaliza `shift_config` de Supabase. */
function normalizeConfig(raw) {
  if (!raw || typeof raw !== 'object') {
    throw new Error('shift_config ausente');
  }
  const workDays = Number(raw.workDays);
  const restDays = Number(raw.restDays);
  if (!Number.isInteger(workDays) || workDays <= 0) {
    throw new Error('shift_config.workDays inválido');
  }
  if (!Number.isInteger(restDays) || restDays <= 0) {
    throw new Error('shift_config.restDays inválido');
  }
  if (typeof raw.startDate !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(raw.startDate)) {
    throw new Error('shift_config.startDate inválido');
  }
  return {
    workDays,
    restDays,
    startDate: parseDateKey(raw.startDate),
    includeQuotes: raw.includeQuotes !== false,
    overrides: raw.overrides && typeof raw.overrides === 'object' ? raw.overrides : {},
  };
}

/** Extrae el tipo (`work`/`rest`/`custom`) de una excepción, si es válida. */
function overrideType(override) {
  if (!override) {
    return null;
  }
  const type = typeof override === 'string' ? override : override.type;
  return type === 'work' || type === 'rest' || type === 'custom' ? type : null;
}

/** Tipo de día efectivo: la excepción manda sobre el patrón. */
function dayTypeAt(date, config) {
  const override = overrideType(config.overrides[formatDateKey(date)]);
  if (override) {
    return override;
  }
  const cycleLength = config.workDays + config.restDays;
  const diff = diffDays(config.startDate, date);
  const index = ((diff % cycleLength) + cycleLength) % cycleLength;
  return index < config.workDays ? 'work' : 'rest';
}

/**
 * Hito del día con las mismas reglas que `computeMineCycleMilestones`.
 *
 * Los límites del bloque se recorren sin ventana artificial para que un
 * `ShiftOverride` que alarga o acorta el turno no desplace los cálculos.
 * Devuelve la clave del hito o `null`.
 */
function milestoneFor(date, config) {
  const isWork = (day) => dayTypeAt(day, config) === 'work';
  let winner = null;
  const consider = (key) => {
    if (winner === null || MILESTONES[key].priority < MILESTONES[winner].priority) {
      winner = key;
    }
  };

  const todayType = dayTypeAt(date, config);
  if (todayType === 'work') {
    let start = date;
    while (isWork(addDays(start, -1))) {
      start = addDays(start, -1);
    }
    let end = date;
    while (isWork(addDays(end, 1))) {
      end = addDays(end, 1);
    }
    const dayInBlock = diffDays(start, date);
    const blockLength = diffDays(start, end) + 1;

    if (dayInBlock === 0) {
      consider('workStart');
    }
    if (dayInBlock === blockLength - 1) {
      consider('workEnd');
    }
    if (blockLength >= 4) {
      if (dayInBlock === Math.floor(blockLength / 2) - 1) {
        consider('workMidpoint');
      }
      if (dayInBlock === blockLength - 3) {
        consider('twoDaysBeforeDescent');
      }
    }
  } else if (
    todayType === 'rest' &&
    dayTypeAt(addDays(date, 1), config) === 'rest' &&
    isWork(addDays(date, 2))
  ) {
    consider('twoDaysBeforeAscent');
  }

  return winner;
}

/** Aviso del día: hito, o frase en día de trabajo sin hito, o nada. */
function notificationFor(date, config, random = Math.random) {
  const milestone = milestoneFor(date, config);
  if (milestone) {
    return {
      title: MILESTONES[milestone].title,
      body: MILESTONES[milestone].message,
      kind: milestone,
    };
  }
  if (config.includeQuotes && dayTypeAt(date, config) === 'work') {
    return {
      title: 'Motivación del día',
      body: QUOTES[Math.floor(random() * QUOTES.length)],
      kind: 'quote',
    };
  }
  return null;
}

// --------------------------------------------------------------------------
// Supabase y Web Push
// --------------------------------------------------------------------------

/** Lee una variable de entorno obligatoria o falla con un mensaje claro. */
function requireEnv(name) {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Falta la variable de entorno ${name}`);
  }
  return value;
}

async function main() {
  const vapidPublicKey = requireEnv('VAPID_PUBLIC_KEY');
  const vapidPrivateKey = requireEnv('VAPID_PRIVATE_KEY');
  const vapidSubject = requireEnv('VAPID_SUBJECT');
  const supabaseUrl = requireEnv('SUPABASE_URL').replace(/\/$/, '');
  const serviceRoleKey = requireEnv('SUPABASE_SERVICE_ROLE_KEY');
  const sendTest = process.env.SEND_TEST === 'true';

  webpush.setVapidDetails(vapidSubject, vapidPublicKey, vapidPrivateKey);

  const supabaseHeaders = {
    apikey: serviceRoleKey,
    Authorization: `Bearer ${serviceRoleKey}`,
  };

  const response = await fetch(
    `${supabaseUrl}/rest/v1/push_subscribers?select=device_id,subscription,shift_config`,
    { headers: supabaseHeaders },
  );
  if (!response.ok) {
    throw new Error(`Supabase respondió ${response.status} al listar suscriptores`);
  }
  const subscribers = await response.json();

  const today = todayInSantiago();
  const todayKey = formatDateKey(today);
  let sent = 0;
  let removed = 0;
  let skipped = 0;

  for (const row of subscribers) {
    const subscription = row.subscription;
    if (!subscription || !subscription.endpoint) {
      skipped++;
      continue;
    }

    let payload;
    if (sendTest) {
      payload = { title: 'miturno', body: 'Prueba de avisos push' };
    } else {
      let config;
      try {
        config = normalizeConfig(row.shift_config);
      } catch (error) {
        console.warn(`Suscriptor ${row.device_id} omitido: ${error.message}`);
        skipped++;
        continue;
      }
      payload = notificationFor(today, config);
      if (!payload) {
        skipped++;
        continue;
      }
    }

    try {
      await webpush.sendNotification(
        subscription,
        JSON.stringify({ title: payload.title, body: payload.body }),
      );
      sent++;
    } catch (error) {
      const statusCode = error && error.statusCode;
      if (statusCode === 404 || statusCode === 410) {
        // Suscripción caducada: se elimina la fila para no reintentar.
        const deletion = await fetch(
          `${supabaseUrl}/rest/v1/push_subscribers?device_id=eq.${encodeURIComponent(row.device_id)}`,
          { method: 'DELETE', headers: supabaseHeaders },
        );
        if (!deletion.ok) {
          console.warn(
            `No se pudo eliminar ${row.device_id}: Supabase respondió ${deletion.status}`,
          );
        } else {
          removed++;
        }
      } else {
        console.warn(
          `No se pudo enviar a ${row.device_id}: ${error && error.message ? error.message : error}`,
        );
      }
    }
  }

  console.log(
    `Hoy en America/Santiago: ${todayKey}. Enviados: ${sent}. ` +
      `Eliminados: ${removed}. Omitidos: ${skipped}.`,
  );
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
