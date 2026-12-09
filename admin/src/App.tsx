import { lazy, Suspense, type ReactNode } from "react";
import { BrowserRouter, Navigate, Route, Routes } from "react-router";
import { AppShell } from "@/components/layout/AppShell";
import { LoadingRows } from "@/components/common";
import { useAuth } from "@/lib/auth";
import { ForgotPasswordPage, LoginPage, RegisterPage, VerifyEmailPage } from "@/pages/auth";

const OverviewPage = lazy(() => import("@/pages/overview").then((m) => ({ default: m.OverviewPage })));
const ApprovalsPage = lazy(() => import("@/pages/approvals").then((m) => ({ default: m.ApprovalsPage })));
const UsersPage = lazy(() => import("@/pages/users").then((m) => ({ default: m.UsersPage })));
const DisputesPage = lazy(() => import("@/pages/disputes").then((m) => ({ default: m.DisputesPage })));
const MaterialsPage = lazy(() => import("@/pages/materials").then((m) => ({ default: m.MaterialsPage })));
const PricingPage = lazy(() => import("@/pages/pricing").then((m) => ({ default: m.PricingPage })));
const ProfilePage = lazy(() => import("@/pages/profile").then((m) => ({ default: m.ProfilePage })));

function RequireAuth({ children }: { children: ReactNode }) {
  const { session } = useAuth();
  return session ? children : <Navigate to="/admin/login" replace />;
}

const page = (el: ReactNode) => <Suspense fallback={<LoadingRows rows={6} />}>{el}</Suspense>;

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/admin/login" element={<LoginPage />} />
        <Route path="/admin/register" element={<RegisterPage />} />
        <Route path="/admin/forgot-password" element={<ForgotPasswordPage />} />
        <Route path="/admin/verify-email/:token" element={<VerifyEmailPage />} />
        <Route
          element={
            <RequireAuth>
              <AppShell />
            </RequireAuth>
          }
        >
          <Route index element={page(<OverviewPage />)} />
          <Route path="approvals" element={page(<ApprovalsPage />)} />
          <Route path="users" element={page(<UsersPage />)} />
          <Route path="disputes" element={page(<DisputesPage />)} />
          <Route path="disputes/:id" element={page(<DisputesPage />)} />
          <Route path="materials" element={page(<MaterialsPage />)} />
          <Route path="pricing" element={page(<PricingPage />)} />
          <Route path="profile" element={page(<ProfilePage />)} />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  );
}
