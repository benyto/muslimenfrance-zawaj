import { Link } from "react-router";
import { ArrowRight, ChevronRight, MessageCircle, Plus } from "lucide-react";
import { useConversations } from "~/lib/queries/useConversations";
import { cn } from "~/lib/cn";

export function ProfileDiscussion({ profileId, buttonClassName, listOnly = false }: {
  profileId: string;
  buttonClassName?: string;
  listOnly?: boolean;
}) {
  const { data: conversations, isError } = useConversations();
  const known = Array.isArray(conversations) && !isError;
  const conversation = conversations?.find((row) => row.other_profile_id === profileId);
  // A missing count means an older server, not a zero-message conversation.
  const total = conversation ? conversation.message_count : 0;
  const unread = Number(conversation?.unread_count ?? 0);
  const existing = conversation !== undefined && total !== 0;
  if (listOnly && (!known || !existing)) return null;
  const label = !known ? "Discussion" : existing ? "Reprendre la discussion" : "Commencer une discussion";
  const totalLabel = typeof total === "number" ? `${total} message${total === 1 ? "" : "s"}` : undefined;
  const unreadLabel = `${unread} nouveau${unread === 1 ? "" : "x"}`;
  const description = [label, !listOnly && known && totalLabel, known && (!listOnly || unread > 0) && unreadLabel].filter(Boolean).join(" · ");
  const ActionIcon = !known ? ChevronRight : existing ? ArrowRight : Plus;
  return (
    <Link
      to={`/messages/${profileId}`}
      aria-label={description}
      title={description}
      data-testid={`discussion-${profileId}`}
      className={cn(
        "inline-flex min-h-11 w-fit max-w-full shrink-0 items-center justify-center gap-2 rounded-full border border-line px-3 text-sm text-muted transition-colors hover:border-primary hover:bg-primary-soft hover:text-primary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary",
        known && unread > 0 && "border-primary/25 bg-primary-soft text-primary",
        buttonClassName,
      )}
    >
      <MessageCircle className="h-4 w-4 shrink-0" aria-hidden="true" />
      {!listOnly && known && typeof total === "number" && (
        <span className="tabular font-medium" title={totalLabel} aria-hidden="true">
          {new Intl.NumberFormat("fr", { notation: "compact", maximumFractionDigits: 1 }).format(total)}
        </span>
      )}
      {known && unread > 0 && (
        <span title={unreadLabel} aria-hidden="true" className="tabular min-w-5 rounded-full bg-accent px-1.5 py-0.5 text-center text-[11px] font-semibold leading-none text-ink">
          {unread > 99 ? "99+" : unread}
        </span>
      )}
      {!listOnly && <ActionIcon className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />}
    </Link>
  );
}
