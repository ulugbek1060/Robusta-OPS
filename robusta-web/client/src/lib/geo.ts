interface Located {
  lat?: number | null;
  lng?: number | null;
}

/** True only when both coordinates are present — half a pair is not a location. */
export function hasLocation(place: Located): place is { lat: number; lng: number } {
  return typeof place.lat === 'number' && typeof place.lng === 'number';
}

export function formatCoords(lat: number, lng: number): string {
  return `${lat.toFixed(5)}, ${lng.toFixed(5)}`;
}

/**
 * A provider-neutral maps link. Google's `search?api=1` form is honoured by the
 * OS map app on both iOS and Android, so this opens natively on a phone and in
 * a browser tab on a desktop.
 */
export function mapsUrl(lat: number, lng: number): string {
  return `https://www.google.com/maps/search/?api=1&query=${lat},${lng}`;
}
