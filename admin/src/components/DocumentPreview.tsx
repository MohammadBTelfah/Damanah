import { useState } from "react";
import { ExternalLink, FileText } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useI18n } from "@/lib/i18n";
import { cn } from "@/lib/utils";

/** Private documents come as short-lived signed links. Show the image when it is one, else a link. */
export function DocumentPreview({ url, label, className }: { url?: string | null; label: string; className?: string }) {
  const { t } = useI18n();
  const [broken, setBroken] = useState(false);
  if (!url) {
    return (
      <div className={cn("grid aspect-[4/3] place-items-center rounded-lg border border-dashed text-xs text-faint", className)}>
        {t("No document uploaded")}
      </div>
    );
  }
  const isPdf = /\.pdf($|\?)|format=pdf|\/raw\//i.test(url);
  return (
    <div className={cn("overflow-hidden rounded-lg border bg-deepest", className)}>
      {!broken && !isPdf ? (
        <a href={url} target="_blank" rel="noopener noreferrer" className="block" aria-label={t("Open {label} in a new tab", { label })}>
          <img src={url} alt={label} loading="lazy" referrerPolicy="no-referrer" onError={() => setBroken(true)} className="aspect-[4/3] w-full object-contain" />
        </a>
      ) : (
        <div className="grid aspect-[4/3] place-items-center p-4 text-center">
          <div>
            <FileText className="mx-auto size-6 text-faint" />
            <p className="mt-2 text-xs text-muted-foreground">{label}</p>
          </div>
        </div>
      )}
      <div className="flex items-center justify-between gap-2 border-t px-3 py-2">
        <span className="truncate text-xs text-muted-foreground">{label}</span>
        <Button asChild variant="ghost" size="xs">
          <a href={url} target="_blank" rel="noopener noreferrer">
            <ExternalLink data-icon="inline-start" />
            {t("Open file")}
          </a>
        </Button>
      </div>
    </div>
  );
}
