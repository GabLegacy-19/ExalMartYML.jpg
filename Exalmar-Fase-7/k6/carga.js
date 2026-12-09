import http from 'k6/http';
import { check } from 'k6';

const target = __ENV.DESTINO;
const database = __ENV.BASE || '';
const rate = Number(__ENV.RPS);
const duration = __ENV.DURACION;

if (!Number.isInteger(rate) || rate < 1 || rate > 30 ||
    !['1m', '2m', '5m'].includes(duration)) {
  throw new Error('Usa de 1 a 30 RPS y una duración de 1m, 2m o 5m.');
}

let url;
let marker;
if (target === 'odoo' && /^[A-Za-z0-9_.-]+$/.test(database) && database !== 'postgres') {
  url = 'http://odoo.exalmar-dev.svc:8069/web/login?db=' + encodeURIComponent(database);
  marker = 'oe_login_form';
} else if (target === 'pesaje') {
  url = 'http://10.44.30.10/pesaje-lab/';
  marker = 'Pesaje y acopio';
} else {
  throw new Error('Selecciona Pesaje u Odoo dev con una base ficticia válida.');
}

const requests = target === 'odoo' ? http.expectedStatuses(200, 302, 303, 307, 308)
  : http.expectedStatuses(200);

export const options = {
  discardResponseBodies: false,
  noCookiesReset: true,
  summaryTrendStats: ['avg', 'med', 'p(95)', 'max'],
  scenarios: {
    pico: {
      executor: 'constant-arrival-rate',
      rate,
      timeUnit: '1s',
      duration,
      //preAllocatedVUs: Math.min(20, Math.max(4, rate)),
      preAllocatedVUs: target === 'odoo' ? Math.min(30, Math.max(12, rate)) : Math.min(20, Math.max(4, rate)),
      maxVUs: 30,
      gracefulStop: '10s',
    },
  },
  thresholds: {
    http_req_failed: [{ threshold: 'rate<0.01', abortOnFail: true, delayAbortEval: '30s' }],
    checks: [{ threshold: 'rate>0.99', abortOnFail: true, delayAbortEval: '30s' }],
    http_req_duration: ['p(95)<800'],
    dropped_iterations: ['count==0'],
  },
};

export default function () {
  let response = http.get(url, {
    redirects: 0,
    timeout: '5s',
    responseCallback: requests,
    tags: { name: target === 'odoo' ? 'odoo-login' : 'pesaje' },
  });

  // Algunas configuraciones de Odoo seleccionan primero la BD y redirigen a /web/login.
  for (let redirects = 0; target === 'odoo' && response.status === 302 &&
       redirects < 2; redirects += 1) {
    const location = response.headers.Location || '';
    const host = 'http://odoo.exalmar-dev.svc:8069';
    const path = location.startsWith(host + '/') ? location.slice(host.length) : location;
    if (!/^\/web\/login(?:\?|$)/.test(path)) break;
    response = http.get(host + path, {
      redirects: 0,
      timeout: '5s',
      responseCallback: requests,
      tags: { name: 'odoo-login' },
    });
  }

  check(response, {
    'HTTP 200 y página esperada': (r) => r.status === 200 &&
      typeof r.body === 'string' && r.body.includes(marker),
  });
}
