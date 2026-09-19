import { request } from './http';
import type { StaffSession } from '../types/session';

/** The staff app's own sign-in surface. Nothing owner-related lives here. */
export const staffApi = {
  login: (phone: string, password: string) =>
    request<StaffSession>('/staff-auth/login', { method: 'POST', body: JSON.stringify({ phone, password }) }),
  logout: () => request<{ ok: true }>('/staff-auth/logout', { method: 'POST' }),
  me: () => request<StaffSession>('/staff-auth/me'),
};
