import http from 'k6/http';
import { check, fail, sleep } from 'k6';

export const options = {
  stages: [
    { duration: '15s', target: 10 }, // ramp-up 10 VUs
    { duration: '30s', target: 25 }, // sustained load 25 VUs
    { duration: '10s', target: 0 },  // ramp-down
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'], // p95 dưới 500ms
    http_req_failed: ['rate<0.01'],   // tỷ lệ lỗi < 1%
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8081';
const API_URL = __ENV.API_URL || 'http://localhost:8080';
const TEST_USER = __ENV.TEST_USER || 'admin';
const TEST_PASS = __ENV.TEST_PASS || 'admin123';

export function setup() {
  const loginRes = http.post(
    `${API_URL}/api/auth/login`,
    JSON.stringify({ username: TEST_USER, password: TEST_PASS }),
    { headers: { 'Content-Type': 'application/json' } }
  );
  let token = '';
  if (loginRes.status === 200) {
    try {
      const body = loginRes.json();
      token = body.token || body.accessToken || '';
    } catch (_) {}
  }
  if (!token) {
    fail(`Login failed (${loginRes.status}) for user '${TEST_USER}' at ${API_URL}/api/auth/login`);
  }
  return { token };
}

export default function (data) {
  // 1. Frontend static bundle (với Gzip / pre-compressed .gz)
  const webRes = http.get(`${BASE_URL}/main.dart.js`, {
    headers: { 'Accept-Encoding': 'gzip' },
  });
  check(webRes, {
    'frontend main.dart.js 200': (r) => r.status === 200,
  });

  // 2. Backend API endpoints (có xác thực JWT)
  const authHeaders = {
    Authorization: `Bearer ${data.token}`,
    'Accept-Encoding': 'gzip',
  };

  const classesRes = http.get(`${API_URL}/api/classes`, { headers: authHeaders });
  check(classesRes, {
    'GET /api/classes 200': (r) => r.status === 200,
  });

  const studentsRes = http.get(`${API_URL}/api/students`, { headers: authHeaders });
  check(studentsRes, {
    'GET /api/students 200': (r) => r.status === 200,
  });

  const notifRes = http.get(`${API_URL}/api/notifications/my-notifications`, { headers: authHeaders });
  check(notifRes, {
    'GET /api/notifications/my-notifications 200': (r) => r.status === 200,
  });

  sleep(0.5);
}
