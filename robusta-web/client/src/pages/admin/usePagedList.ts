import { useCallback, useEffect, useRef, useState } from 'react';
import { EMPTY_PAGE, type Page } from '../../lib/paged';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';

interface Options {
  /** Debounce before refetching — search boxes fire on every keystroke. */
  debounceMs?: number;
}

/**
 * Drives one server-paged table.
 *
 * Filters live on the server, so changing a search term or a status resets to
 * page 1 — staying on page 7 of a result set that just shrank to two pages
 * would show an empty table.
 */
export function usePagedList<T>(
  fetchPage: (page: number, limit: number) => Promise<Page<T>>,
  deps: unknown[],
  { debounceMs = 0 }: Options = {}
) {
  const { t } = useT();
  const [data, setData] = useState<Page<T>>(EMPTY_PAGE as Page<T>);
  const [page, setPage] = useState(1);
  const [limit, setLimit] = useState(25);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  // Only the newest response is allowed to land, so a slow early request
  // cannot overwrite the results of a later one.
  const requestId = useRef(0);

  const load = useCallback(async () => {
    const id = ++requestId.current;
    setLoading(true);
    try {
      const result = await fetchPage(page, limit);
      if (id !== requestId.current) return;
      setData(result);
      setError('');
    } catch (err) {
      if (id !== requestId.current) return;
      setError(errorMessage(err, t('list.loadFailed')));
    } finally {
      if (id === requestId.current) setLoading(false);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [page, limit, t, ...deps]);

  useEffect(() => {
    if (!debounceMs) {
      load();
      return;
    }
    const t = setTimeout(load, debounceMs);
    return () => clearTimeout(t);
  }, [load, debounceMs]);

  // A filter change makes the current page number meaningless.
  // eslint-disable-next-line react-hooks/exhaustive-deps
  useEffect(() => setPage(1), deps);

  return { ...data, loading, error, page, setPage, limit, setLimit, reload: load };
}
