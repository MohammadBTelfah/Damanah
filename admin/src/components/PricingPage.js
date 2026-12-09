import React, { useCallback, useEffect, useState } from "react";
import {
  Alert, Box, Button, Chip, CircularProgress, Paper, Stack, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TextField, Typography,
} from "@mui/material";
import {
  getLabourRates, saveLabourRates, getPriceHistory, reestimateOpenProjects,
} from "../Service/AdminPricingApi";

const jod = (v) => (v === null || v === undefined ? "—" : `${Number(v).toLocaleString("en-US", { maximumFractionDigits: 2 })} JOD`);
const errMsg = (e) => e?.response?.data?.message || e.message || "Something went wrong";

function Section({ title, subtitle, children, action }) {
  return (
    <Paper variant="outlined" sx={{ p: 3, mb: 3 }}>
      <Stack direction="row" alignItems="flex-start" justifyContent="space-between" spacing={2} sx={{ mb: 2 }}>
        <Box>
          <Typography variant="h6">{title}</Typography>
          {subtitle && <Typography variant="body2" color="text.secondary">{subtitle}</Typography>}
        </Box>
        {action}
      </Stack>
      {children}
    </Paper>
  );
}

function LabourRates({ onSaved }) {
  const [trades, setTrades] = useState(null);
  const [draft, setDraft] = useState({});
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState(null);

  const load = useCallback(async () => {
    try {
      const t = await getLabourRates();
      setTrades(t);
      setDraft(Object.fromEntries(t.map((x) => [x.key, String(x.rate)])));
    } catch (e) {
      setMsg({ type: "error", text: errMsg(e) });
    }
  }, []);
  useEffect(() => { load(); }, [load]);

  const invalid = (v) => v === "" || !Number.isFinite(Number(v)) || Number(v) < 0 || Number(v) > 10000;
  const changed = trades?.filter((t) => Number(draft[t.key]) !== t.rate) || [];
  const hasError = trades?.some((t) => invalid(draft[t.key]));

  const save = async () => {
    setSaving(true);
    setMsg(null);
    try {
      const rates = Object.fromEntries(changed.map((t) => [t.key, Number(draft[t.key])]));
      const r = await saveLabourRates(rates);
      setMsg({ type: "success", text: `${r.message}. Re-price open projects below to apply them` });
      await load();
      onSaved?.();
    } catch (e) {
      setMsg({ type: "error", text: errMsg(e) });
    } finally {
      setSaving(false);
    }
  };

  return (
    <Section
      title="Labour rates"
      subtitle="JOD per unit of work. Used for every new estimate. A trade is priced only when its material is in the estimate"
      action={
        <Button variant="contained" disabled={!changed.length || hasError || saving} onClick={save}>
          {saving ? "Saving" : changed.length ? `Save ${changed.length} change${changed.length > 1 ? "s" : ""}` : "Save"}
        </Button>
      }
    >
      {msg && <Alert severity={msg.type} sx={{ mb: 2 }}>{msg.text}</Alert>}
      {!trades ? <CircularProgress size={24} /> : (
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell>Trade</TableCell>
              <TableCell>Unit</TableCell>
              <TableCell align="right">Default</TableCell>
              <TableCell align="right" sx={{ width: 160 }}>Rate, JOD</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {trades.map((t) => (
              <TableRow key={t.key}>
                <TableCell>{t.label}</TableCell>
                <TableCell>{t.unit === "m3" ? "m³" : "m²"}</TableCell>
                <TableCell align="right" sx={{ color: "text.secondary" }}>{t.defaultRate}</TableCell>
                <TableCell align="right">
                  <TextField
                    size="small"
                    type="number"
                    value={draft[t.key] ?? ""}
                    error={invalid(draft[t.key])}
                    inputProps={{ min: 0, max: 10000, step: 0.5, style: { textAlign: "right" } }}
                    onChange={(e) => setDraft((d) => ({ ...d, [t.key]: e.target.value }))}
                  />
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}
    </Section>
  );
}

function Reestimate() {
  const [busy, setBusy] = useState(null);
  const [result, setResult] = useState(null);
  const [error, setError] = useState(null);

  const run = async (dryRun) => {
    if (!dryRun && !window.confirm("Update the estimates of all draft and open projects and notify their owners?")) return;
    setBusy(dryRun ? "check" : "apply");
    setError(null);
    try {
      setResult(await reestimateOpenProjects(dryRun));
    } catch (e) {
      setError(errMsg(e));
    } finally {
      setBusy(null);
    }
  };

  const rows = (result?.results || []).filter((r) => r.error || Math.abs((r.after ?? 0) - (r.before ?? 0)) >= 0.01);

  return (
    <Section
      title="Re-price open projects"
      subtitle="Draft and open projects get today's material and labour prices. Projects with an accepted offer keep their estimate. Owners are told when theirs moves by 1% or more"
      action={
        <Stack direction="row" spacing={1}>
          <Button variant="outlined" disabled={!!busy} onClick={() => run(true)}>{busy === "check" ? "Checking" : "Check first"}</Button>
          <Button variant="contained" disabled={!!busy || !result?.dryRun || !result.changed} onClick={() => run(false)}>
            {busy === "apply" ? "Updating" : "Update estimates"}
          </Button>
        </Stack>
      }
    >
      {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
      {result && (
        <Alert severity={result.dryRun ? "info" : "success"} sx={{ mb: 2 }}>
          {result.dryRun
            ? `${result.checked} project(s) checked, ${result.changed} would change. Nothing saved yet`
            : `${result.changed} estimate(s) updated out of ${result.checked}`}
        </Alert>
      )}
      {rows.length > 0 && (
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell>Project</TableCell>
              <TableCell>Status</TableCell>
              <TableCell align="right">Before</TableCell>
              <TableCell align="right">After</TableCell>
              <TableCell align="right">Change</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {rows.map((r) => (
              <TableRow key={r.projectId}>
                <TableCell>{r.title}</TableCell>
                <TableCell>{r.status}</TableCell>
                {r.error ? (
                  <TableCell colSpan={3} sx={{ color: "error.main" }}>{r.error}</TableCell>
                ) : (
                  <>
                    <TableCell align="right">{jod(r.before)}</TableCell>
                    <TableCell align="right">{jod(r.after)}</TableCell>
                    <TableCell align="right">{r.changePct === null ? "—" : `${r.changePct > 0 ? "+" : ""}${r.changePct}%`}</TableCell>
                  </>
                )}
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}
    </Section>
  );
}

function History({ reloadKey }) {
  const [rows, setRows] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    getPriceHistory(150).then(setRows).catch((e) => setError(errMsg(e)));
  }, [reloadKey]);

  return (
    <Section title="Price history" subtitle="Every change to a material price or labour rate, newest first">
      {error && <Alert severity="error">{error}</Alert>}
      {!rows && !error && <CircularProgress size={24} />}
      {rows && rows.length === 0 && <Typography color="text.secondary">No price changes yet</Typography>}
      {rows && rows.length > 0 && (
        <TableContainer sx={{ maxHeight: 480 }}>
          <Table size="small" stickyHeader>
            <TableHead>
              <TableRow>
                <TableCell>When</TableCell>
                <TableCell>Item</TableCell>
                <TableCell align="right">Old</TableCell>
                <TableCell align="right">New</TableCell>
                <TableCell align="right">Change</TableCell>
                <TableCell>By</TableCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {rows.map((r) => {
                const pct = r.oldPrice > 0 && r.newPrice !== null ? ((r.newPrice - r.oldPrice) / r.oldPrice) * 100 : null;
                return (
                  <TableRow key={r._id}>
                    <TableCell sx={{ whiteSpace: "nowrap" }}>{new Date(r.createdAt).toLocaleString()}</TableCell>
                    <TableCell>
                      <Chip size="small" label={r.kind === "labour" ? "Labour" : "Material"} variant="outlined" sx={{ mr: 1 }} />
                      {r.name}{r.kind === "material" && r.variantLabel ? ` · ${r.variantLabel}` : ""}
                      {r.unit ? <Typography component="span" variant="body2" color="text.secondary"> / {r.unit}</Typography> : null}
                    </TableCell>
                    <TableCell align="right">{r.oldPrice === null ? "Added" : jod(r.oldPrice)}</TableCell>
                    <TableCell align="right">{r.newPrice === null ? "Removed" : jod(r.newPrice)}</TableCell>
                    <TableCell align="right" sx={{ color: pct > 0 ? "warning.main" : pct < 0 ? "success.main" : undefined }}>
                      {pct === null ? "—" : `${pct > 0 ? "+" : ""}${pct.toFixed(1)}%`}
                    </TableCell>
                    <TableCell>{r.admin?.name || "—"}</TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        </TableContainer>
      )}
    </Section>
  );
}

export default function PricingPage() {
  const [reloadKey, setReloadKey] = useState(0);
  return (
    <Box sx={{ p: 3, maxWidth: 1100, mx: "auto", width: "100%" }}>
      <Typography variant="h5" sx={{ mb: 0.5 }}>Pricing</Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 3 }}>
        Material prices are edited on the Materials page. Changes there show in the history below
      </Typography>
      <LabourRates onSaved={() => setReloadKey((k) => k + 1)} />
      <Reestimate />
      <History reloadKey={reloadKey} />
    </Box>
  );
}
