import { aDayInMilliseconds, anHourInMilliseconds } from "../shared/helpers";

export const PHOTO_EVERY_MS = aDayInMilliseconds;
const PHOTO_RETRY_MS = anHourInMilliseconds;
const PHOTO_URL = /^https:\/\/profileimages\.torn\.com\/[\w./%-]{1,200}$/;

// Only Torn's own image host
export const isPhotoUrl = (url: unknown): url is string => typeof url === "string" && PHOTO_URL.test(url);

export function photoFromProfile(profile: any): string | undefined {
  const url = profile?.profile_image;
  return isPhotoUrl(url) ? url : undefined;
}

export function photoDue(photoAt: unknown, now: number): boolean {
  return typeof photoAt !== "number" || now - photoAt >= PHOTO_EVERY_MS;
}

// photo: url, null clears, absent keeps
export function photoFields(answer: any, now: number): { photoAt: number; photo?: string | null } {
  if (answer === undefined || answer.error) return { photoAt: now - PHOTO_EVERY_MS + PHOTO_RETRY_MS };
  return { photo: photoFromProfile(answer) ?? null, photoAt: now };
}

export function withPhotos<T extends { authorPlayerId?: unknown }>(rows: T[], photos: Map<number, string>): T[] {
  return rows.map((row) => {
    const photo = photos.get(row.authorPlayerId as number);
    return photo === undefined ? row : { ...row, authorPhoto: photo };
  });
}
