import React, { useCallback, useEffect, useState } from "react";
import {
  Alert, Box, Button, Chip, CircularProgress, Divider, Paper, Stack, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TextField, ToggleButton, ToggleButtonGroup, Typography,
} from "@mui/material";
import { listDisputes, getDispute, updateDispute, replyDispute } from "../Service/AdminDisputesApi";

const errMsg = (e) => e?.response?.data?.message || e.message || "Something went wrong";
const jod = (v) => `${Number(v || 0).toLocaleString("en-US")} JOD`;
const when = (d) => (d ? new Date(d).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short" }) : "");
const REASON = { quality: "Work quality", delay: "Delay", payment: "Payment", scope: "Scope of work", other: "Other" };
const STATUS = {
  open: { label: "Open", color: "warning" },
  in_review: { label: "In review", color: "info" },
  resolved: { label: "Resolved", color: "success" },
  rejected: { label: "Rejected", color: "default" },
};
const WHO = { client: "Client", contractor: "Contractor", admin: "Damanah team" };

function StatusChip({ status }) {
  const s = STATUS[status] || { label: status, color: "default" };
  return <Chip size="small" label={s.label} color={s.color} variant="outlined" />;
}

function Detail({ id, onBack, onChanged }) {
  const [d, setD] = useState(null);
  const [msg, setMsg] = useState(null);
  const [reply, setReply] = useState("");
  const [decision, setDecision] = useState("");
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      setD(await getDispute(id));
    } catch (e) {
      setMsg({ type: "error", text: errMsg(e) });
    }
  }, [id]);
  useEffect(() => { load(); }, [load]);

  const act = async (fn, ok) => {
    setBusy(true);
    setMsg(null);
    try {
      await fn();
      setMsg({ type: "success", text: ok });
      await load();
      onChanged();
    } catch (e) {
      setMsg({ type: "error", text: errMsg(e) });
    } finally {
      setBusy(false);
    }
  };

  if (!d) return msg ? <Alert severity="error">{msg.text}</Alert> : <CircularProgress />;
  const open = d.status === "open" || d.status === "in_review";
  const stage = d.milestoneId && d.contract?.milestones?.find((m) => String(m._id) === String(d.milestoneId));

  return (
    <Box>
      <Button onClick={onBack} sx={{ mb: 2 }}>Back to all disputes</Button>
      {msg && <Alert severity={msg.type} sx={{ mb: 2 }}>{msg.text}</Alert>}

      <Paper variant="outlined" sx={{ p: 3, mb: 3 }}>
        <Stack direction="row" justifyContent="space-between" alignItems="flex-start" spacing={2}>
          <Box>
            <Typography variant="h6">{d.project?.title || "Project"}</Typography>
            <Typography variant="body2" color="text.secondary">
              {REASON[d.reason]}{d.milestoneTitle ? ` · stage "${d.milestoneTitle}"` : ""} · opened by the {d.openedByRole} on {when(d.createdAt)}
            </Typography>
          </Box>
          <StatusChip status={d.status} />
        </Stack>
        <Typography sx={{ mt: 2, whiteSpace: "pre-wrap" }}>{d.description}</Typography>

        <Divider sx={{ my: 2 }} />
        <Stack direction={{ xs: "column", md: "row" }} spacing={4}>
          {["client", "contractor"].map((k) => (
            <Box key={k}>
              <Typography variant="body2" color="text.secondary">{WHO[k]}</Typography>
              <Typography>{d[k]?.name}</Typography>
              <Typography variant="body2" color="text.secondary">{d[k]?.phone} {d[k]?.email}</Typography>
            </Box>
          ))}
          {d.contract && (
            <Box>
              <Typography variant="body2" color="text.secondary">Contract</Typography>
              <Typography>{jod(d.contract.agreedPrice)} · {d.contract.status}</Typography>
              {stage && <Typography variant="body2" color="text.secondary">Stage: {jod(stage.amount)}, {stage.status}</Typography>}
            </Box>
          )}
        </Stack>
      </Paper>

      <Paper variant="outlined" sx={{ p: 3, mb: 3 }}>
        <Typography variant="h6" sx={{ mb: 1 }}>Replies</Typography>
        {d.comments.length === 0 && <Typography color="text.secondary">No replies yet</Typography>}
        {d.comments.map((c) => (
          <Box key={c._id} sx={{ py: 1.5 }}>
            <Typography variant="body2" color="text.secondary">{WHO[c.byRole]} · {when(c.createdAt)}</Typography>
            <Typography sx={{ whiteSpace: "pre-wrap" }}>{c.text}</Typography>
          </Box>
        ))}
        {open && (
          <Stack direction="row" spacing={2} sx={{ mt: 2 }}>
            <TextField fullWidth size="small" multiline maxRows={6} placeholder="Ask either side for details" value={reply}
              inputProps={{ maxLength: 2000 }} onChange={(e) => setReply(e.target.value)} />
            <Button variant="outlined" disabled={busy || !reply.trim()}
              onClick={() => act(async () => { await replyDispute(d._id, reply.trim()); setReply(""); }, "Reply sent to both sides")}>
              Reply
            </Button>
          </Stack>
        )}
      </Paper>

      {open ? (
        <Paper variant="outlined" sx={{ p: 3 }}>
          <Typography variant="h6">Decision</Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>Both sides get a notification with this text</Typography>
          <TextField fullWidth multiline minRows={3} placeholder="What was decided and what each side does next" value={decision}
            inputProps={{ maxLength: 2000 }} onChange={(e) => setDecision(e.target.value)} />
          <Stack direction="row" spacing={2} sx={{ mt: 2 }}>
            <Button variant="contained" color="success" disabled={busy || !decision.trim()}
              onClick={() => act(() => updateDispute(d._id, "resolved", decision.trim()), "Dispute resolved")}>
              Resolve
            </Button>
            <Button variant="outlined" color="inherit" disabled={busy || !decision.trim()}
              onClick={() => act(() => updateDispute(d._id, "rejected", decision.trim()), "Dispute rejected")}>
              Reject
            </Button>
            {d.status === "open" && (
              <Button disabled={busy} onClick={() => act(() => updateDispute(d._id, "in_review"), "Marked in review, both sides were told")}>
                Mark in review
              </Button>
            )}
          </Stack>
        </Paper>
      ) : (
        <Paper variant="outlined" sx={{ p: 3 }}>
          <Typography variant="h6">Decision</Typography>
          <Typography variant="body2" color="text.secondary">{when(d.resolvedAt)}</Typography>
          <Typography sx={{ mt: 1, whiteSpace: "pre-wrap" }}>{d.resolution}</Typography>
        </Paper>
      )}
    </Box>
  );
}

export default function DisputesPage() {
  const [filter, setFilter] = useState("open");
  const [rows, setRows] = useState(null);
  const [error, setError] = useState("");
  const [selected, setSelected] = useState(null);

  const load = useCallback(async () => {
    setError("");
    try {
      setRows(await listDisputes(filter === "all" ? undefined : filter));
    } catch (e) {
      setError(errMsg(e));
    }
  }, [filter]);
  useEffect(() => { load(); }, [load]);

  return (
    <Box sx={{ p: 3, maxWidth: 1200 }}>
      <Typography variant="h5" sx={{ mb: 0.5 }}>Disputes</Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 3 }}>
        Problems raised by clients and contractors on projects with a contract
      </Typography>

      {selected ? (
        <Detail id={selected} onBack={() => setSelected(null)} onChanged={load} />
      ) : (
        <>
          <ToggleButtonGroup size="small" exclusive value={filter} onChange={(_, v) => v && setFilter(v)} sx={{ mb: 2 }}>
            <ToggleButton value="open">Open</ToggleButton>
            <ToggleButton value="in_review">In review</ToggleButton>
            <ToggleButton value="resolved">Resolved</ToggleButton>
            <ToggleButton value="rejected">Rejected</ToggleButton>
            <ToggleButton value="all">All</ToggleButton>
          </ToggleButtonGroup>
          {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
          {!rows ? (
            <CircularProgress />
          ) : rows.length === 0 ? (
            <Typography color="text.secondary">No disputes here</Typography>
          ) : (
            <TableContainer component={Paper} variant="outlined">
              <Table size="small">
                <TableHead>
                  <TableRow>
                    <TableCell>Project</TableCell>
                    <TableCell>Reason</TableCell>
                    <TableCell>Opened by</TableCell>
                    <TableCell>Client</TableCell>
                    <TableCell>Contractor</TableCell>
                    <TableCell>Opened</TableCell>
                    <TableCell>Status</TableCell>
                  </TableRow>
                </TableHead>
                <TableBody>
                  {rows.map((r) => (
                    <TableRow key={r._id} hover sx={{ cursor: "pointer" }} onClick={() => setSelected(r._id)}>
                      <TableCell>{r.project?.title}{r.milestoneTitle ? ` · ${r.milestoneTitle}` : ""}</TableCell>
                      <TableCell>{REASON[r.reason]}</TableCell>
                      <TableCell>{WHO[r.openedByRole]}</TableCell>
                      <TableCell>{r.client?.name}</TableCell>
                      <TableCell>{r.contractor?.name}</TableCell>
                      <TableCell>{when(r.createdAt)}</TableCell>
                      <TableCell><StatusChip status={r.status} /></TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </TableContainer>
          )}
        </>
      )}
    </Box>
  );
}
