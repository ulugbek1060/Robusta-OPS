import { useEffect, useMemo, useState } from 'react';
import { ClockCounterClockwise, Sliders, Warning } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import type { LoyaltySettings, PointsMismatch } from '../../types/loyalty';
import { useOwner } from './OwnerContext';
import PointsHistory from '../../components/loyalty/PointsHistory';

const TABS = [
  { key: 'rules', Icon: Sliders },
  { key: 'history', Icon: ClockCounterClockwise },
] as const;

type Tab = (typeof TABS)[number]['key'];

/** A sample ticket for the "what does this rule mean" line. */
const EXAMPLE_TOTAL = 60_000;

/**
 * Loyalty points across the chain (docs/loyalty-points.md): how customers earn
 * them, and every change to every balance.
 */
export default function OwnerLoyalty() {
  const { t } = useT();
  const [tab, setTab] = useState<Tab>('rules');
  const { branches } = useOwner();
  const live = useMemo(() => branches.filter((b) => !b.archived).map(({ id, name }) => ({ id, name })), [branches]);

  return (
    <div className="ow-shop">
      <div className="ow-shop-tabs" role="tablist">
        {TABS.map(({ key, Icon }) => (
          <button key={key} role="tab" aria-selected={tab === key} className={`tag ${tab === key ? 'tag-teal' : 'tag-neutral'}`} onClick={() => setTab(key)}>
            <Icon />
            {t(`loyalty.tab.${key}`)}
          </button>
        ))}
      </div>

      <Mismatches branches={live} />
      {tab === 'rules' && <RulesForm />}
      {tab === 'history' && <PointsHistory load={ownerApi.pointsMoves} csvUrl={ownerApi.pointsMovesCsvUrl} branches={live} />}
    </div>
  );
}

function RulesForm() {
  const { t } = useT();
  const { flash } = useUi();
  const [settings, setSettings] = useState<LoyaltySettings | null>(null);
  const [enabled, setEnabled] = useState(true);
  const [earnPer, setEarnPer] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const show = (s: LoyaltySettings) => {
    setSettings(s);
    setEnabled(s.enabled);
    setEarnPer(String(s.earnPer));
  };

  useEffect(() => {
    ownerApi
      .loyaltySettings()
      .then(show)
      .catch((err) => setError(errorMessage(err, t('common.somethingWrong'))));
  }, [t]);

  if (!settings) return error ? <p className="ow-shop-error">{error}</p> : <p className="ow-shop-loading text-muted">{t('common.loading')}</p>;

  const { min, max } = settings.limits.earnPer;
  const per = Number(earnPer);
  const valid = Number.isInteger(per) && per >= min && per <= max;
  const changed = enabled !== settings.enabled || per !== settings.earnPer;

  const save = async () => {
    if (!valid) {
      setError(t('loyalty.earnPerRange', { min: sum(min), max: sum(max) }));
      return;
    }
    setSaving(true);
    setError('');
    try {
      show(await ownerApi.saveLoyaltySettings({ enabled, earnPer: per }));
      flash(t('loyalty.saved'));
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="ow-loyalty-card">
      <label className="ow-loyalty-switch">
        <input type="checkbox" checked={enabled} onChange={(e) => setEnabled(e.target.checked)} />
        <span>
          <strong>{t('loyalty.enabled')}</strong>
          <span className="text-muted fs-13">{t(enabled ? 'loyalty.onHint' : 'loyalty.offHint')}</span>
        </span>
      </label>

      <div className="field">
        <label htmlFor="earn-per">{t('loyalty.earnPer')}</label>
        <input
          id="earn-per"
          className="input"
          type="number"
          inputMode="numeric"
          min={min}
          max={max}
          step={100}
          value={earnPer}
          disabled={!enabled}
          onChange={(e) => setEarnPer(e.target.value)}
        />
        {enabled && valid && (
          <span className="text-muted fs-13">{t('loyalty.example', { total: sum(EXAMPLE_TOTAL), n: Math.floor(EXAMPLE_TOTAL / per) })}</span>
        )}
      </div>

      <p className="text-muted fs-13" style={{ margin: 0 }}>
        {t('loyalty.appliesHint')}
      </p>
      {settings.updatedAt && (
        <p className="text-muted fs-12" style={{ margin: 0 }}>
          {t('loyalty.updated', { when: new Date(settings.updatedAt).toLocaleString(), who: settings.updatedBy ?? '' })}
        </p>
      )}
      {error && <p className="ow-shop-error">{error}</p>}

      <div style={{ display: 'flex', gap: 8 }}>
        <button className="btn btn-ghost" disabled={!changed || saving} onClick={() => show(settings)}>
          {t('common.cancel')}
        </button>
        <button className="btn btn-primary" disabled={!changed || saving} onClick={save}>
          {saving ? t('common.saving') : t('common.save')}
        </button>
      </div>
    </div>
  );
}

/** Customers whose balance and history disagree; normally none, so normally nothing shows. */
function Mismatches({ branches }: { branches: { id: string; name: string }[] }) {
  const { t } = useT();
  const [rows, setRows] = useState<PointsMismatch[]>([]);
  useEffect(() => {
    ownerApi
      .pointsMismatches()
      .then((r) => setRows(r.docs))
      .catch(() => setRows([]));
  }, []);
  if (!rows.length) return null;
  const branchName = (id: string) => branches.find((b) => b.id === id)?.name ?? id;
  return (
    <div className="ow-loyalty-warn" role="alert">
      <Warning />
      <div>
        <strong>{t('loyalty.mismatch', { n: rows.length })}</strong>
        <div className="fs-13">
          {rows.slice(0, 5).map((r) => (
            <div key={r.customerId}>
              {t('loyalty.mismatchRow', { name: r.name, branch: branchName(r.branchId), balance: r.balance, history: r.history })}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
