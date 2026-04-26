(function () {
  const host = window.chrome && window.chrome.webview ? window.chrome.webview : null;

  const TEXT = {
    appTitle: "\u5e94\u7528",
    availableTitle: "\u684c\u9762\u5feb\u6377\u65b9\u5f0f",
    searchPlaceholder: "\u641c\u7d22",
    add: "\u6dfb\u52a0",
    addAll: "\u5168\u90e8\u6dfb\u52a0",
    restoreAll: "\u5168\u90e8\u6062\u590d",
    close: "\u5173\u95ed",
    back: "\u8fd4\u56de",
    fatalTitle: "\u5e94\u7528\u89c6\u56fe\u52a0\u8f7d\u5931\u8d25",
    empty: "\u6682\u65e0\u9879\u76ee",
    newGroup: "\u65b0\u5206\u7ec4",
    groupEditorTitle: "\u5e94\u7528\u5206\u7ec4",
    groupEditorDesc: "\u53ef\u4fee\u6539\u7ec4\u540d\u79f0\u3001\u79fb\u51fa\u6210\u5458\uff0c\u6216\u76f4\u63a5\u89e3\u6563\u5f53\u524d\u5206\u7ec4",
    groupNameLabel: "\u7ec4\u540d\u79f0",
    saveName: "\u4fdd\u5b58\u540d\u79f0",
    open: "\u6253\u5f00",
    removeFromGroup: "\u79fb\u51fa\u5206\u7ec4",
    dissolveGroup: "\u89e3\u6563\u5206\u7ec4",
    memberCountSuffix: "\u4e2a\u6210\u5458",
    prevPage: "\u4e0a\u4e00\u9875",
    nextPage: "\u4e0b\u4e00\u9875",
    confirmTitleFallback: "\u8bf7\u786e\u8ba4",
    processing: "\u6b63\u5728\u5904\u7406...",
    adding: "\u6b63\u5728\u6dfb\u52a0..."
  };

  function post(type, payload) {
    if (!host) {
      return;
    }

    host.postMessage({ type, payload });
  }

  function stringifyError(error) {
    if (!error) {
      return "Unknown error";
    }

    if (typeof error === "string") {
      return error;
    }

    if (error instanceof Error) {
      return error.stack || error.message || String(error);
    }

    try {
      return JSON.stringify(error);
    } catch {
      return String(error);
    }
  }

  function reportError(stage, error) {
    const message = stringifyError(error);
    post("js_error", { stage, message });
    return message;
  }

  function showFatalError(message) {
    const root = document.getElementById("root");
    if (!root) {
      return;
    }

    root.innerHTML =
      '<div style="height:100%;display:flex;align-items:center;justify-content:center;padding:24px;color:#ffd2d2;font:14px/1.6 Microsoft YaHei UI,Segoe UI,sans-serif;text-align:center;">' +
      "<div>" +
      `<div style='font-size:18px;font-weight:700;margin-bottom:8px;'>${TEXT.fatalTitle}</div>` +
      `<div style='white-space:pre-wrap;max-width:560px;opacity:.9;'>${message}</div>` +
      "</div>" +
      "</div>";
  }

  window.addEventListener("error", (event) => {
    const message = reportError("window.error", event.error || event.message || "Unknown error");
    showFatalError(message);
  });

  window.addEventListener("unhandledrejection", (event) => {
    const message = reportError("window.unhandledrejection", event.reason || "Unhandled promise rejection");
    showFatalError(message);
  });

  try {
    if (!window.React || !window.ReactDOM) {
      throw new Error("React or ReactDOM was not loaded.");
    }

    const { createElement: h, useEffect, useMemo, useRef, useState } = React;

    function sendSearchMessage(mode, keyword) {
      post(mode === "available" ? "available_search" : "selected_search", { keyword });
    }

    function sendGoToPage(mode, pageIndex) {
      post("goto_page", { mode, pageIndex });
    }

    function postAfterPaint(type, payload) {
      window.requestAnimationFrame(() => {
        window.setTimeout(() => post(type, payload), 0);
      });
    }

    function ActionButton(props) {
      const className = ["toolbar-button"];
      if (props.primary) {
        className.push("primary");
      }
      if (props.iconOnly) {
        className.push("icon-only");
      }
      if (props.danger) {
        className.push("danger");
      }
      if (props.busy) {
        className.push("busy");
      }

      return h(
        "button",
        {
          type: "button",
          className: className.join(" "),
          disabled: !!props.disabled,
          onClick: props.onClick,
          title: props.title || ""
        },
        props.icon ? h("span", { className: "toolbar-icon", "aria-hidden": "true" }, props.icon) : null,
        props.label ? h("span", { className: "toolbar-label" }, props.label) : null
      );
    }

    function SearchBox(props) {
      return h(
        "label",
        { className: "search-box" },
        h("span", { className: "search-icon", "aria-hidden": "true" }, "\u2315"),
        h("input", {
          value: props.value || "",
          onChange: (event) => props.onChange(event.target.value),
          placeholder: props.placeholder || TEXT.searchPlaceholder
        })
      );
    }

    function PageDots(props) {
      if (!props.visible) {
        return null;
      }

      const dots = [];
      for (let index = 0; index < (props.totalPages || 1); index += 1) {
        dots.push(
          h("button", {
            key: index,
            type: "button",
            className: index === (props.pageIndex || 0) ? "page-dot active" : "page-dot",
            "aria-label": `Page ${index + 1}`,
            onClick: () => props.onSelect(index)
          })
        );
      }

      return h(
        "div",
        {
          className: "page-dots-shell",
          ref: props.shellRef || null,
          onPointerDown: props.onPointerDown,
          onPointerMove: props.onPointerMove,
          onPointerUp: props.onPointerUp,
          onPointerCancel: props.onPointerCancel
        },
        h("div", { className: "page-dots" }, dots),
        h("div", { className: "page-dots-text" }, `${(props.pageIndex || 0) + 1} / ${props.totalPages || 1}`)
      );
    }

    function GroupEditorModal(props) {
      const editor = props.editor || { visible: false };
      const [name, setName] = useState(editor.groupName || TEXT.newGroup);
      const [pageIndex, setPageIndex] = useState(0);
      const memberSwipeRef = useRef({
        active: false,
        pointerId: -1,
        startX: 0,
        deltaX: 0
      });

      useEffect(() => {
        setName(editor.groupName || TEXT.newGroup);
        setPageIndex(0);
      }, [editor.groupId, editor.groupName]);

      if (!editor.visible) {
        return null;
      }

      const members = Array.isArray(editor.members) ? editor.members : [];
      const pageSize = 9;
      const totalPages = Math.max(1, Math.ceil(members.length / pageSize));
      const safePageIndex = Math.min(pageIndex, totalPages - 1);
      const visibleMembers = members.slice(safePageIndex * pageSize, safePageIndex * pageSize + pageSize);

      function goToPage(nextPage) {
        setPageIndex(Math.max(0, Math.min(totalPages - 1, nextPage)));
      }

      function startMemberSwipe(event) {
        if (totalPages <= 1) {
          return;
        }

        memberSwipeRef.current = {
          active: true,
          pointerId: event.pointerId,
          startX: event.clientX,
          deltaX: 0
        };
      }

      function moveMemberSwipe(event) {
        const swipe = memberSwipeRef.current;
        if (!swipe.active || swipe.pointerId !== event.pointerId) {
          return;
        }

        swipe.deltaX = event.clientX - swipe.startX;
      }

      function finishMemberSwipe() {
        const swipe = memberSwipeRef.current;
        if (!swipe.active) {
          return;
        }

        memberSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          deltaX: 0
        };

        if (Math.abs(swipe.deltaX) < 42) {
          return;
        }

        if (swipe.deltaX < 0) {
          goToPage(safePageIndex + 1);
        } else {
          goToPage(safePageIndex - 1);
        }
      }

      function cancelMemberSwipe() {
        memberSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          deltaX: 0
        };
      }

      return h(
        "div",
        { className: "modal-backdrop" },
        h(
          "div",
          { className: "group-modal" },
          h(
            "div",
            { className: "group-modal-header" },
            h(
              "div",
              null,
              h("div", { className: "group-modal-title" }, TEXT.groupEditorTitle),
              h("div", { className: "group-modal-subtitle" }, TEXT.groupEditorDesc)
            ),
            h(
              "button",
              {
                type: "button",
                className: "group-modal-close",
                onClick: () => post("close_group_editor", {})
              },
              "\u00d7"
              )
            ),
            h(
              "div",
              {
                className: "group-member-panel",
                onPointerDown: startMemberSwipe,
                onPointerMove: moveMemberSwipe,
                onPointerUp: finishMemberSwipe,
                onPointerCancel: cancelMemberSwipe
              },
              members.length === 0
                ? h("div", { className: "group-member-empty" }, TEXT.empty)
                : h(
                    "div",
                    { className: "group-member-grid" },
                    visibleMembers.map((member) =>
                      h(
                        "button",
                        {
                          key: member.path,
                          type: "button",
                          className: "group-member-tile",
                          title: member.label || "",
                          onClick: () => post("open_group_member", { path: member.path })
                        },
                        h(
                          "div",
                          { className: "group-member-tile-icon" },
                          member.icon ? h("img", { src: member.icon, alt: "" }) : null
                        ),
                        h("div", { className: "group-member-tile-label" }, member.label || ""),
                        h(
                          "button",
                          {
                            type: "button",
                            className: "group-member-remove",
                            title: TEXT.removeFromGroup,
                            onClick: (event) => {
                              event.stopPropagation();
                              post("ungroup_member", { path: member.path });
                            }
                          },
                          "\u00d7"
                        )
                      )
                    )
                  ),
              totalPages > 1
                ? h(
                    "div",
                    { className: "group-member-pager" },
                    Array.from({ length: totalPages }, (_, index) =>
                      h("button", {
                        key: index,
                        type: "button",
                        className: index === safePageIndex ? "group-member-dot active" : "group-member-dot",
                        "aria-label": `Page ${index + 1}`,
                        onClick: () => goToPage(index)
                      })
                    )
                  )
                : null
            ),
            h(
              "div",
              { className: "group-modal-footer" },
              h(
                "div",
                { className: "group-footer-name" },
                h("div", { className: "group-name-label" }, TEXT.groupNameLabel),
                h("input", {
                  className: "group-name-input",
                  value: name,
                  onChange: (event) => setName(event.target.value),
                  onKeyDown: (event) => {
                    if (event.key === "Enter") {
                      event.preventDefault();
                      post("save_group_name", { groupId: editor.groupId, name });
                    }
                  }
                }),
                h(ActionButton, {
                  label: TEXT.saveName,
                  primary: true,
                  onClick: () => post("save_group_name", { groupId: editor.groupId, name })
                })
              ),
              h(
                "div",
                { className: "group-modal-footer-actions" },
                h(
                  "div",
                  { className: "group-member-count" },
                  `${editor.memberCount || members.length} ${TEXT.memberCountSuffix}`
                ),
                h(ActionButton, {
                  label: TEXT.dissolveGroup,
                  danger: true,
                  onClick: () => post("dissolve_group", { groupId: editor.groupId })
                }),
                h(ActionButton, {
                  label: TEXT.close,
                  onClick: () => post("close_group_editor", {})
                })
              )
            )
          )
      );
    }

    function ConfirmModal(props) {
      const dialog = props.dialog || { visible: false };
      if (!dialog.visible) {
        return null;
      }

      const isProcessing = !!dialog.processing || !!props.localProcessing;
      const messageLines = String(dialog.message || "")
        .split(/\r?\n/)
        .filter((line) => line.trim().length > 0);

      return h(
        "div",
        { className: "modal-backdrop confirm-backdrop" },
        h(
          "div",
          { className: "confirm-modal" },
          h(
            "div",
            { className: "confirm-modal-header" },
            h("div", { className: "confirm-modal-title" }, dialog.title || TEXT.confirmTitleFallback),
            h(
              "button",
              {
                type: "button",
                className: "confirm-modal-close",
                disabled: isProcessing,
                onClick: () => {
                  if (!isProcessing) {
                    post("cancel_confirm", {});
                  }
                }
              },
              "\u00d7"
            )
          ),
          h(
            "div",
            { className: "confirm-modal-body" },
            h("div", { className: "confirm-modal-icon", "aria-hidden": "true" }, "?"),
            h(
              "div",
              { className: "confirm-modal-copy" },
              messageLines.length > 0
                ? messageLines.map((line, index) =>
                    h("p", { key: `${index}-${line}` }, line)
                  )
                : h("p", null, ""),
              isProcessing
                ? h("div", { className: "confirm-modal-processing" }, dialog.processingText || TEXT.processing)
                : null
            )
          ),
          h(
            "div",
            { className: "confirm-modal-footer" },
            h(ActionButton, {
              label: isProcessing ? (dialog.processingText || TEXT.processing) : (dialog.confirmLabel || "\u786e\u8ba4"),
              primary: true,
              busy: isProcessing,
              disabled: isProcessing,
              onClick: () => {
                if (!isProcessing && props.onConfirm) {
                  props.onConfirm();
                }
              }
            }),
            h(ActionButton, {
              label: dialog.cancelLabel || "\u53d6\u6d88",
              disabled: isProcessing,
              onClick: () => {
                if (!isProcessing) {
                  post("cancel_confirm", {});
                }
              }
            })
          )
        )
      );
    }

    function App() {
      const [state, setState] = useState({
        mode: "selected",
        title: TEXT.appTitle,
        availableTitle: TEXT.availableTitle,
        cards: [],
        emptyText: "",
        selectedCount: 0,
        availableCount: 0,
        groupCount: 0,
        searchKeyword: "",
        pageIndex: 0,
        totalPages: 1,
        canPrev: false,
        canNext: false,
        canRestoreAll: false,
        canAddAll: false,
        dragEnabled: true,
        groupEditor: { visible: false },
        confirmDialog: { visible: false }
      });
      const [pendingItemPaths, setPendingItemPaths] = useState({});
      const [localConfirmBusy, setLocalConfirmBusy] = useState(false);
      const [busyMessage, setBusyMessage] = useState("");
      const [searchInput, setSearchInput] = useState("");
      const [draggingKey, setDraggingKey] = useState("");
      const [dropTarget, setDropTarget] = useState("");
      const [dropAction, setDropAction] = useState("");
      const [overlay, setOverlay] = useState({ visible: false, x: -9999, y: -9999, card: null });
      const [displayPageIndex, setDisplayPageIndex] = useState(0);
      const [pageAnimation, setPageAnimation] = useState("");
      const [dragEdgeHint, setDragEdgeHint] = useState("");
      const shellRef = useRef(null);
      const contentStageRef = useRef(null);
      const pagerShellRef = useRef(null);
      const longPressTimerRef = useRef(null);
      const dropTargetRef = useRef("");
      const dropActionRef = useRef("");
      const dragEdgeHintRef = useRef("");
      const dragStateRef = useRef({
        activeKey: "",
        pendingKey: "",
        pressed: false,
        pointerId: -1,
        card: null,
        activated: false,
        moved: false,
        cancelled: false,
        startX: 0,
        startY: 0,
        lastX: 0,
        lastY: 0,
        offsetX: 0,
        offsetY: 0,
        cardWidth: 0,
        cardHeight: 0
      });
      const pagerSwipeRef = useRef({
        active: false,
        pointerId: -1,
        startX: 0,
        deltaX: 0
      });
      const viewportSwipeRef = useRef({
        active: false,
        pointerId: -1,
        startX: 0,
        startY: 0,
        deltaX: 0,
        deltaY: 0
      });
      const wheelPagingRef = useRef({
        lastPageAt: 0
      });
      const dragAutoPageRef = useRef({
        direction: 0,
        timerId: null,
        cooldownUntil: 0
      });
      const pendingPageRef = useRef(null);
      const previousPageRef = useRef(0);
      const pageAnimationTimerRef = useRef(null);
      const pendingTimersRef = useRef({});
      const busyMessageTimerRef = useRef(null);
      const busyClearTimerRef = useRef(null);
      const busyFeedbackRef = useRef({ startedAt: 0, minVisibleMs: 0 });
      const suppressedClickRef = useRef({ key: "", timerId: null });

      useEffect(() => {
        if (!host) {
          return undefined;
        }

        const onMessage = (event) => {
          const message = event.data;
          if (!message || message.type !== "state") {
            return;
          }

          const payload = message.payload || {};
          setState(payload);
          setSearchInput(payload.searchKeyword || "");
          setDisplayPageIndex(payload.pageIndex || 0);
          setLocalConfirmBusy(!!(payload.confirmDialog && payload.confirmDialog.processing));
          if (payload.confirmDialog && payload.confirmDialog.processing) {
            showBusyFeedback(payload.confirmDialog.processingText || TEXT.processing, 900);
          } else {
            clearBusyFeedbackAfterMinimum();
          }
          Object.values(pendingTimersRef.current).forEach((timerId) => window.clearTimeout(timerId));
          pendingTimersRef.current = {};
          setPendingItemPaths({});
          pendingPageRef.current = null;
        };

        host.addEventListener("message", onMessage);
        post("ready", {});
        return () => host.removeEventListener("message", onMessage);
      }, []);

      useEffect(() => {
        return () => {
          clearLongPressTimer();
          clearDragAutoPageTimer();
          if (busyMessageTimerRef.current) {
            window.clearTimeout(busyMessageTimerRef.current);
            busyMessageTimerRef.current = null;
          }
          if (busyClearTimerRef.current) {
            window.clearTimeout(busyClearTimerRef.current);
            busyClearTimerRef.current = null;
          }
          Object.values(pendingTimersRef.current).forEach((timerId) => window.clearTimeout(timerId));
          pendingTimersRef.current = {};
          if (pageAnimationTimerRef.current) {
            window.clearTimeout(pageAnimationTimerRef.current);
          }
          if (suppressedClickRef.current.timerId) {
            window.clearTimeout(suppressedClickRef.current.timerId);
            suppressedClickRef.current.timerId = null;
          }
        };
      }, []);

      useEffect(() => {
        const nextPage = displayPageIndex || 0;
        const previousPage = previousPageRef.current;

        if (nextPage === previousPage) {
          return;
        }

        setPageAnimation(nextPage > previousPage ? "slide-left" : "slide-right");
        previousPageRef.current = nextPage;

        if (pageAnimationTimerRef.current) {
          window.clearTimeout(pageAnimationTimerRef.current);
        }

        pageAnimationTimerRef.current = window.setTimeout(() => {
          setPageAnimation("");
          pageAnimationTimerRef.current = null;
        }, 220);
      }, [displayPageIndex]);

      const cards = Array.isArray(state.cards) ? state.cards : [];
      const mode = state.mode === "available" ? "available" : "selected";
      const confirmVisible = !!(state.confirmDialog && state.confirmDialog.visible);
      const dragEnabled =
        !!state.dragEnabled &&
        mode === "selected" &&
        !(state.groupEditor && state.groupEditor.visible) &&
        !confirmVisible;
      const totalPages = Math.max(1, state.totalPages || 1);
      const currentPageIndex = Math.min(displayPageIndex || 0, totalPages - 1);
      const canPrevPage = currentPageIndex > 0;
      const canNextPage = currentPageIndex < totalPages - 1;
      const AUTO_PAGE_DWELL_MS = 520;
      const AUTO_PAGE_COOLDOWN_MS = 900;

      function resetBusyFeedback() {
        busyFeedbackRef.current = { startedAt: 0, minVisibleMs: 0 };
        setBusyMessage("");
        if (busyMessageTimerRef.current) {
          window.clearTimeout(busyMessageTimerRef.current);
          busyMessageTimerRef.current = null;
        }
        if (busyClearTimerRef.current) {
          window.clearTimeout(busyClearTimerRef.current);
          busyClearTimerRef.current = null;
        }
      }

      function clearBusyFeedbackAfterMinimum() {
        const feedback = busyFeedbackRef.current;
        if (!feedback.startedAt) {
          resetBusyFeedback();
          return;
        }

        const remaining = feedback.minVisibleMs - (Date.now() - feedback.startedAt);
        if (remaining <= 0) {
          resetBusyFeedback();
          return;
        }

        if (busyClearTimerRef.current) {
          window.clearTimeout(busyClearTimerRef.current);
        }

        busyClearTimerRef.current = window.setTimeout(() => {
          busyClearTimerRef.current = null;
          resetBusyFeedback();
        }, remaining);
      }

      function showBusyFeedback(message, minVisibleMs) {
        busyFeedbackRef.current = {
          startedAt: Date.now(),
          minVisibleMs: Math.max(0, minVisibleMs || 0)
        };
        setBusyMessage(message || TEXT.processing);
        if (busyClearTimerRef.current) {
          window.clearTimeout(busyClearTimerRef.current);
          busyClearTimerRef.current = null;
        }
        if (busyMessageTimerRef.current) {
          window.clearTimeout(busyMessageTimerRef.current);
        }

        busyMessageTimerRef.current = window.setTimeout(() => {
          resetBusyFeedback();
        }, 10000);
      }

      function markItemPending(path) {
        if (!path) {
          return;
        }

        showBusyFeedback(TEXT.adding, 700);

        setPendingItemPaths((previous) => {
          if (previous[path]) {
            return previous;
          }

          return { ...previous, [path]: true };
        });

        if (pendingTimersRef.current[path]) {
          window.clearTimeout(pendingTimersRef.current[path]);
        }

        pendingTimersRef.current[path] = window.setTimeout(() => {
          setPendingItemPaths((previous) => {
            if (!previous[path]) {
              return previous;
            }

            const next = { ...previous };
            delete next[path];
            return next;
          });

          delete pendingTimersRef.current[path];
        }, 10000);
      }

      function requestPage(targetPage) {
        const clampedPage = Math.max(0, Math.min(totalPages - 1, targetPage));
        if (clampedPage === currentPageIndex || pendingPageRef.current === clampedPage) {
          return;
        }

        pendingPageRef.current = clampedPage;
        setDisplayPageIndex(clampedPage);
        sendGoToPage(mode, clampedPage);
      }

      function suppressNextCardClick(cardKey) {
        if (!cardKey) {
          return;
        }

        if (suppressedClickRef.current.timerId) {
          window.clearTimeout(suppressedClickRef.current.timerId);
        }

        suppressedClickRef.current = {
          key: cardKey,
          timerId: window.setTimeout(() => {
            suppressedClickRef.current = { key: "", timerId: null };
          }, 250)
        };
      }

      function shouldIgnoreCardClick(cardKey) {
        if (!cardKey || suppressedClickRef.current.key !== cardKey) {
          return false;
        }

        if (suppressedClickRef.current.timerId) {
          window.clearTimeout(suppressedClickRef.current.timerId);
        }

        suppressedClickRef.current = { key: "", timerId: null };
        return true;
      }

      function getCardKey(card) {
        if (!card) {
          return "";
        }

        if (card.kind === "group") {
          return card.groupId ? "group:" + card.groupId : "";
        }

        return card.path ? "item:" + card.path : "";
      }

      function activateCard(card) {
        if (!card) {
          return;
        }

        if (card.kind === "group") {
          if (card.groupId) {
            post("edit_group", { groupId: card.groupId });
          }
          return;
        }

        if (card.path) {
          post("open_item", { path: card.path });
        }
      }

      function clearDropTargetState() {
        dropTargetRef.current = "";
        dropActionRef.current = "";
        setDropTarget("");
        setDropAction("");
      }

      function syncDragEdgeHint(nextHint) {
        if (dragEdgeHintRef.current === nextHint) {
          return;
        }

        dragEdgeHintRef.current = nextHint;
        setDragEdgeHint(nextHint);
      }

      function isCenterDropZone(rect, clientX, clientY) {
        if (!rect || rect.width <= 0 || rect.height <= 0) {
          return false;
        }

        const relativeX = (clientX - rect.left) / rect.width;
        const relativeY = (clientY - rect.top) / rect.height;
        return relativeX >= 0.24 && relativeX <= 0.76 && relativeY >= 0.2 && relativeY <= 0.7;
      }

      function isItemMergeDropZone(rect, clientX, clientY) {
        if (!rect || rect.width <= 0 || rect.height <= 0) {
          return false;
        }

        const relativeX = (clientX - rect.left) / rect.width;
        const relativeY = (clientY - rect.top) / rect.height;
        return relativeX >= 0.36 && relativeX <= 0.64 && relativeY >= 0.16 && relativeY <= 0.56;
      }

      function resolveDropAction(targetKey, rect, clientX, clientY, sourceCard) {
        if (!targetKey || !sourceCard) {
          return "";
        }

        const sourceIsItem = sourceCard.kind === "item";

        if (targetKey.startsWith("item:")) {
          return sourceIsItem && isItemMergeDropZone(rect, clientX, clientY) ? "merge" : "swap";
        }

        if (targetKey.startsWith("group:")) {
          return sourceIsItem && isCenterDropZone(rect, clientX, clientY) ? "assign" : "swap";
        }

        return "";
      }

      function findDropTarget(clientX, clientY, sourceCard) {
        const element = document.elementFromPoint(clientX, clientY);
        const target = element && element.closest ? element.closest("[data-drop-key]") : null;
        if (!target) {
          clearDropTargetState();
          return;
        }

        const targetKey = target.getAttribute("data-drop-key") || "";
        const sourceKey = getCardKey(sourceCard);
        if (!targetKey || targetKey === sourceKey) {
          clearDropTargetState();
          return;
        }

        const targetRect = target.getBoundingClientRect();
        const nextAction = resolveDropAction(targetKey, targetRect, clientX, clientY, sourceCard);
        if (!nextAction) {
          clearDropTargetState();
          return;
        }

        dropTargetRef.current = targetKey;
        dropActionRef.current = nextAction;
        setDropTarget(targetKey);
        setDropAction(nextAction);
      }

      function clearDragAutoPageTimer() {
        const current = dragAutoPageRef.current;
        if (current.timerId) {
          window.clearTimeout(current.timerId);
        }

        dragAutoPageRef.current = {
          direction: 0,
          timerId: null,
          cooldownUntil: current.cooldownUntil || 0
        };
        syncDragEdgeHint("");
      }

      function updateDragAutoPaging(clientX, clientY) {
        const current = dragStateRef.current;
        if (!current.activated || current.cancelled) {
          clearDragAutoPageTimer();
          return;
        }

        const stage = contentStageRef.current;
        if (!stage) {
          clearDragAutoPageTimer();
          return;
        }

        const rect = stage.getBoundingClientRect();
        const horizontalThreshold = Math.max(84, Math.min(144, rect.width * 0.1));
        const verticalPadding = 10;
        const cardWidth = current.cardWidth || 0;
        const cardHeight = current.cardHeight || 0;
        const cardLeft = clientX - current.offsetX;
        const cardRight = cardLeft + cardWidth;
        const cardTop = clientY - current.offsetY;
        const cardBottom = cardTop + cardHeight;
        let direction = 0;

        if (cardBottom < rect.top + verticalPadding || cardTop > rect.bottom - verticalPadding) {
          clearDragAutoPageTimer();
          return;
        }

        if (cardLeft <= rect.left + horizontalThreshold && canPrevPage) {
          direction = -1;
        } else if (cardRight >= rect.right - horizontalThreshold && canNextPage) {
          direction = 1;
        }

        const autoPage = dragAutoPageRef.current;
        if (direction === 0) {
          clearDragAutoPageTimer();
          return;
        }

        syncDragEdgeHint(direction < 0 ? "prev" : "next");

        if (performance.now() < (autoPage.cooldownUntil || 0)) {
          clearDragAutoPageTimer();
          syncDragEdgeHint(direction < 0 ? "prev" : "next");
          dragAutoPageRef.current.direction = direction;
          dragAutoPageRef.current.cooldownUntil = autoPage.cooldownUntil || 0;
          return;
        }

        if (autoPage.direction === direction && autoPage.timerId) {
          return;
        }

        clearDragAutoPageTimer();
        dragAutoPageRef.current.direction = direction;
        dragAutoPageRef.current.cooldownUntil = autoPage.cooldownUntil || 0;
        dragAutoPageRef.current.timerId = window.setTimeout(() => {
          const latest = dragStateRef.current;
          const nextCooldownUntil = performance.now() + AUTO_PAGE_COOLDOWN_MS;
          dragAutoPageRef.current = {
            direction: 0,
            timerId: null,
            cooldownUntil: nextCooldownUntil
          };

          if (!latest.activated || latest.cancelled || !latest.card) {
            return;
          }

          clearDropTargetState();
          requestPage(currentPageIndex + direction);

          window.setTimeout(() => {
            if (!dragStateRef.current.activated || dragStateRef.current.cancelled) {
              return;
            }

            updateDragAutoPaging(dragStateRef.current.lastX, dragStateRef.current.lastY);
          }, 40);
        }, AUTO_PAGE_DWELL_MS);
      }

      function clearLongPressTimer() {
        if (longPressTimerRef.current) {
          window.clearTimeout(longPressTimerRef.current);
          longPressTimerRef.current = null;
        }
      }

      function startDrag(event, card) {
        if (!dragEnabled || !card || confirmVisible) {
          return;
        }

        const cardKey = getCardKey(card);
        if (!cardKey) {
          return;
        }

        const rect = event.currentTarget.getBoundingClientRect();
        dragStateRef.current = {
          activeKey: "",
          pendingKey: cardKey,
          pressed: true,
          pointerId: event.pointerId,
          card,
          activated: false,
          moved: false,
          cancelled: false,
          startX: event.clientX,
          startY: event.clientY,
          lastX: event.clientX,
          lastY: event.clientY,
          offsetX: event.clientX - rect.left,
          offsetY: event.clientY - rect.top,
          cardWidth: rect.width,
          cardHeight: rect.height
        };

        clearLongPressTimer();
        longPressTimerRef.current = window.setTimeout(() => {
          const current = dragStateRef.current;
          if (!current.pressed || current.cancelled || current.pendingKey !== cardKey) {
            return;
          }

          current.activeKey = cardKey;
          current.activated = true;
          setDraggingKey(cardKey);
          setOverlay({
            visible: true,
            x: current.startX - current.offsetX,
            y: current.startY - current.offsetY,
            card
          });
        }, 320);

        setOverlay({ visible: false, x: -9999, y: -9999, card });
      }

      function moveDrag(event) {
        const current = dragStateRef.current;
        if ((!current.pressed && !current.activeKey) || !dragEnabled) {
          return;
        }

        const deltaX = event.clientX - current.startX;
        const deltaY = event.clientY - current.startY;
        const distance = Math.hypot(deltaX, deltaY);
        current.lastX = event.clientX;
        current.lastY = event.clientY;

        if (!current.activated) {
          if (distance >= 18) {
            current.cancelled = true;
            current.pressed = false;
            clearLongPressTimer();
          }
          return;
        }

        if (current.cancelled) {
          return;
        }

        const moved = current.moved || distance >= 8;
        current.moved = moved;

        if (!moved) {
          return;
        }

        setOverlay((prev) => ({
          visible: true,
          x: event.clientX - current.offsetX,
          y: event.clientY - current.offsetY,
          card: prev.card
        }));

        findDropTarget(event.clientX, event.clientY, current.card);
        updateDragAutoPaging(event.clientX, event.clientY);
      }

      function finishDrag() {
        clearLongPressTimer();
        clearDragAutoPageTimer();
        const sourceKey = dragStateRef.current.activeKey;
        const pendingKey = dragStateRef.current.pendingKey;
        const activated = dragStateRef.current.activated;
        const moved = dragStateRef.current.moved;
        const cancelled = dragStateRef.current.cancelled;
        const sourceCard = dragStateRef.current.card;
        const target = dropTargetRef.current;
        const action = dropActionRef.current;

        dragStateRef.current = {
          activeKey: "",
          pendingKey: "",
          pressed: false,
          pointerId: -1,
          card: null,
          activated: false,
          moved: false,
          cancelled: false,
          startX: 0,
          startY: 0,
          lastX: 0,
          lastY: 0,
          offsetX: 0,
          offsetY: 0,
          cardWidth: 0,
          cardHeight: 0
        };

        setDraggingKey("");
        setOverlay({ visible: false, x: -9999, y: -9999, card: null });
        clearDropTargetState();

        const interactionKey = sourceKey || pendingKey;

        if (!dragEnabled) {
          return;
        }

        if (cancelled) {
          suppressNextCardClick(interactionKey);
          return;
        }

        if (!activated) {
          return;
        }

        suppressNextCardClick(interactionKey);

        if (!sourceKey || !sourceCard) {
          return;
        }

        if (!moved) {
          activateCard(sourceCard);
          return;
        }

        if (!target || !action) {
          return;
        }

        if (action === "swap") {
          post("swap_entries", { sourceKey, targetKey: target });
          return;
        }

        if (action === "merge" && sourceCard.kind === "item" && target.startsWith("item:")) {
          const targetPath = target.slice(5);
          if (targetPath && sourceCard.path && targetPath !== sourceCard.path) {
            post("merge_items", { sourcePath: sourceCard.path, targetPath });
          }
          return;
        }

        if (action === "assign" && sourceCard.kind === "item" && target.startsWith("group:")) {
          const groupId = target.slice(6);
          if (groupId) {
            post("assign_to_group", { sourcePath: sourceCard.path, groupId });
          }
        }
      }

      function cancelDrag() {
        clearLongPressTimer();
        clearDragAutoPageTimer();
        dragStateRef.current = {
          activeKey: "",
          pendingKey: "",
          pressed: false,
          pointerId: -1,
          card: null,
          activated: false,
          moved: false,
          cancelled: false,
          startX: 0,
          startY: 0,
          lastX: 0,
          lastY: 0,
          offsetX: 0,
          offsetY: 0,
          cardWidth: 0,
          cardHeight: 0
        };
        setDraggingKey("");
        clearDropTargetState();
        setOverlay({ visible: false, x: -9999, y: -9999, card: null });
      }

      function startViewportSwipe(event) {
        if ((state.totalPages || 1) <= 1 || (state.groupEditor && state.groupEditor.visible)) {
          return;
        }

        if (dragStateRef.current.activated) {
          return;
        }

        viewportSwipeRef.current = {
          active: true,
          pointerId: event.pointerId,
          startX: event.clientX,
          startY: event.clientY,
          deltaX: 0,
          deltaY: 0
        };
      }

      function moveViewportSwipe(event) {
        const swipe = viewportSwipeRef.current;
        if (!swipe.active || swipe.pointerId !== event.pointerId) {
          return;
        }

        if (dragStateRef.current.activated) {
          cancelViewportSwipe();
          return;
        }

        swipe.deltaX = event.clientX - swipe.startX;
        swipe.deltaY = event.clientY - swipe.startY;
      }

      function finishViewportSwipe() {
        const swipe = viewportSwipeRef.current;
        if (!swipe.active) {
          return;
        }

        const deltaX = swipe.deltaX;
        const deltaY = swipe.deltaY;
        const threshold = 56;
        viewportSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          startY: 0,
          deltaX: 0,
          deltaY: 0
        };

        if (Math.abs(deltaX) < threshold || Math.abs(deltaX) <= Math.abs(deltaY)) {
          return;
        }

        if (deltaX < 0 && canNextPage) {
          requestPage(currentPageIndex + 1);
        } else if (deltaX > 0 && canPrevPage) {
          requestPage(currentPageIndex - 1);
        }
      }

      function cancelViewportSwipe() {
        viewportSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          startY: 0,
          deltaX: 0,
          deltaY: 0
        };
      }

      function handleViewportWheel(event) {
        if (totalPages <= 1 || (state.groupEditor && state.groupEditor.visible)) {
          return;
        }

        const axisDelta = Math.abs(event.deltaX) > Math.abs(event.deltaY) ? event.deltaX : event.deltaY;
        if (Math.abs(axisDelta) < 18) {
          return;
        }

        const now = performance.now();
        if (now - wheelPagingRef.current.lastPageAt < 110) {
          return;
        }

        if (axisDelta > 0 && !canNextPage) {
          return;
        }

        if (axisDelta < 0 && !canPrevPage) {
          return;
        }

        event.preventDefault();
        wheelPagingRef.current.lastPageAt = now;

        if (axisDelta > 0) {
          requestPage(currentPageIndex + 1);
        } else {
          requestPage(currentPageIndex - 1);
        }
      }

      function finishPagerSwipe() {
        const swipe = pagerSwipeRef.current;
        if (!swipe.active) {
          return;
        }

        const deltaX = swipe.deltaX;
        const threshold = 42;
        pagerSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          deltaX: 0
        };

        if (Math.abs(deltaX) < threshold) {
          return;
        }

          if (deltaX < 0 && canNextPage) {
            requestPage(currentPageIndex + 1);
          } else if (deltaX > 0 && canPrevPage) {
            requestPage(currentPageIndex - 1);
          }
        }

      function startPagerSwipe(event) {
        if (totalPages <= 1) {
          return;
        }

        pagerSwipeRef.current = {
          active: true,
          pointerId: event.pointerId,
          startX: event.clientX,
          deltaX: 0
        };
      }

      function movePagerSwipe(event) {
        const swipe = pagerSwipeRef.current;
        if (!swipe.active || swipe.pointerId !== event.pointerId) {
          return;
        }

        swipe.deltaX = event.clientX - swipe.startX;
      }

      function cancelPagerSwipe() {
        pagerSwipeRef.current = {
          active: false,
          pointerId: -1,
          startX: 0,
          deltaX: 0
        };
      }

      function renderItem(card) {
        const targetKey = "item:" + card.path;
        const isDragging = draggingKey === targetKey;
        const isPending = mode === "available" && !!pendingItemPaths[card.path];
        const classes = ["card"];
        if (mode === "available") {
          classes.push("available-card");
        }
        if (isPending) {
          classes.push("pending");
        }
        if (isDragging) {
          classes.push("dragging-hidden");
        }
        if (dropTarget === targetKey) {
          classes.push("drop-target");
          classes.push(dropAction === "swap" ? "drop-target-swap" : "drop-target-merge");
        }

        const rootProps = {
          key: card.path,
          className: classes.join(" "),
          onPointerMove: moveDrag,
          onPointerUp: finishDrag,
          onPointerCancel: cancelDrag
        };

        if (mode === "available") {
          rootProps.onClick = () => {
            if (isPending) {
              return;
            }

            markItemPending(card.path);
            postAfterPaint("add_item", { path: card.path });
          };
        } else {
          rootProps.onClick = () => {
            if (shouldIgnoreCardClick(targetKey)) {
              return;
            }

            activateCard(card);
          };
          if (dragEnabled) {
            rootProps["data-drop-key"] = targetKey;
            rootProps.onPointerDown = (event) => startDrag(event, card);
          }
        }

        return h(
          "div",
          rootProps,
          mode === "selected"
            ? h(
                "div",
                {
                  className: "restore",
                  onPointerDown: (event) => {
                    event.stopPropagation();
                  },
                  onPointerUp: (event) => {
                    event.stopPropagation();
                  },
                  onPointerCancel: (event) => {
                    event.stopPropagation();
                  },
                  onClick: (event) => {
                    event.stopPropagation();
                    post("restore_item", { path: card.path });
                  }
                },
                "\u21ba"
              )
            : h(
                "div",
                {
                  className: "add-badge",
                  onPointerDown: (event) => {
                    event.stopPropagation();
                  },
                  onPointerUp: (event) => {
                    event.stopPropagation();
                  },
                  onPointerCancel: (event) => {
                    event.stopPropagation();
                  },
                  onClick: (event) => {
                    event.stopPropagation();
                    if (isPending) {
                      return;
                    }

                    markItemPending(card.path);
                    postAfterPaint("add_item", { path: card.path });
                  }
                },
                isPending ? "\u2026" : "+"
              ),
          isPending ? h("div", { className: "card-pending-mask" }, TEXT.adding) : null,
          card.icon ? h("img", { className: "icon", src: card.icon, alt: "" }) : h("div", { className: "icon" }),
          h("div", { className: "label" }, card.label || "")
        );
      }

      function renderGroupTiles(card) {
        const tiles = [];
        for (let index = 0; index < 9; index += 1) {
          const item = (card.items || [])[index];
          tiles.push(
            h(
              "div",
              { key: index, className: "group-tile" },
              item && item.icon ? h("img", { src: item.icon, alt: "" }) : null
            )
          );
        }

        return tiles;
      }

      function renderGroup(card) {
        const targetKey = "group:" + card.groupId;
        const classes = ["card"];
        const isDragging = draggingKey === targetKey;
        if (isDragging) {
          classes.push("dragging-hidden");
        }
        if (dropTarget === targetKey) {
          classes.push("drop-target");
          classes.push(dropAction === "swap" ? "drop-target-swap" : "drop-target-merge");
        }

        return h(
          "div",
          {
            key: card.groupId,
            className: `${classes.join(" ")} group-card`,
            "data-drop-key": dragEnabled ? targetKey : undefined,
            onClick: () => {
              if (shouldIgnoreCardClick(targetKey)) {
                return;
              }

              activateCard(card);
            },
            onPointerDown: dragEnabled ? (event) => startDrag(event, card) : undefined,
            onPointerMove: moveDrag,
            onPointerUp: finishDrag,
            onPointerCancel: cancelDrag
          },
          h("div", { className: "group-grid" }, renderGroupTiles(card)),
          h("div", { className: "label" }, card.groupName || TEXT.newGroup),
          h("div", { className: "group-count" }, String(card.count || 0))
        );
      }

      const overlayCard = useMemo(() => overlay.card, [overlay.card]);
      const titleText = mode === "available" ? state.availableTitle || TEXT.availableTitle : state.title || TEXT.appTitle;
      const selectedAddLabel = state.category === "app" ? "\u4ece\u5e94\u7528\u6dfb\u52a0" : TEXT.add;
      const pagerVisible = (state.totalPages || 1) > 1;
      const gridClassName = pageAnimation ? `grid ${pageAnimation}` : "grid";

      return h(
        "div",
        { className: "shell web-shell", ref: shellRef, onPointerMove: moveDrag, onPointerUp: finishDrag, onPointerCancel: cancelDrag },
        h(
          "div",
          { className: "toolbar" },
          h("div", { className: "title" }, titleText),
          h(
            "div",
            { className: "toolbar-actions" },
            mode === "selected"
              ? h(ActionButton, { icon: "+", label: selectedAddLabel, onClick: () => post("show_available", {}) })
              : null,
            h(ActionButton, {
              icon: "\u21ba",
              label: TEXT.restoreAll,
              disabled: !state.canRestoreAll,
              onClick: () => post("restore_all", {})
            }),
            mode === "available"
              ? h(ActionButton, {
                  icon: "+",
                  label: TEXT.addAll,
                  primary: true,
                  disabled: !state.canAddAll,
                  onClick: () => post("add_all", {})
                })
              : null,
            mode === "available"
              ? h(ActionButton, {
                  icon: "\u2039",
                  title: TEXT.back,
                  iconOnly: true,
                  onClick: () => post("close_available", {})
                })
              : null,
            h(ActionButton, { icon: "\u00d7", title: TEXT.close, iconOnly: true, onClick: () => post("close_popup", {}) })
          )
        ),
        h(
          "div",
          { className: "toolbar-subrow" },
          h("div", { className: "summary" }, state.emptyText || TEXT.empty),
          h(SearchBox, {
            value: searchInput,
            onChange: (value) => {
              setSearchInput(value);
              sendSearchMessage(mode, value);
            }
          })
        ),
        h(
          "div",
          {
            className: "content-stage",
            ref: contentStageRef,
            onWheel: handleViewportWheel,
            onPointerDownCapture: startViewportSwipe,
            onPointerMoveCapture: moveViewportSwipe,
            onPointerUpCapture: finishViewportSwipe,
            onPointerCancelCapture: cancelViewportSwipe
          },
          h(
            "div",
            { className: "content-layout" },
            h(
              "div",
              {
                className: dragEdgeHint === "prev" ? "page-edge-hint page-edge-hint-prev active" : "page-edge-hint page-edge-hint-prev"
              },
              h("span", null, TEXT.prevPage)
            ),
            cards.length === 0
              ? h("div", { className: "empty" }, state.emptyText || TEXT.empty)
              : h("div", { className: gridClassName }, cards.map((card) => (card.kind === "group" ? renderGroup(card) : renderItem(card)))),
            h(
              "div",
              {
                className: dragEdgeHint === "next" ? "page-edge-hint page-edge-hint-next active" : "page-edge-hint page-edge-hint-next"
              },
              h("span", null, TEXT.nextPage)
            )
          )
        ),
        h(PageDots, {
          shellRef: pagerShellRef,
          visible: pagerVisible,
          pageIndex: currentPageIndex,
          totalPages,
          onSelect: (pageIndex) => requestPage(pageIndex),
          onPointerDown: startPagerSwipe,
          onPointerMove: movePagerSwipe,
          onPointerUp: finishPagerSwipe,
          onPointerCancel: cancelPagerSwipe
        }),
        h(
          "div",
          {
            className: "drag-overlay",
            style: {
              transform: overlay.visible ? `translate3d(${overlay.x}px, ${overlay.y}px, 0)` : "translate3d(-9999px, -9999px, 0)"
            }
          },
          overlayCard
            ? overlayCard.kind === "group"
              ? h(
                  "div",
                  { className: "card group-card" },
                  h("div", { className: "group-grid" }, renderGroupTiles(overlayCard)),
                  h("div", { className: "label" }, overlayCard.groupName || TEXT.newGroup)
                )
              : h(
                  "div",
                  { className: "card" },
                  overlayCard.icon ? h("img", { className: "icon", src: overlayCard.icon, alt: "" }) : h("div", { className: "icon" }),
                  h("div", { className: "label" }, overlayCard.label || "")
                )
            : null
        ),
        busyMessage
          ? h(
              "div",
              { className: "busy-screen" },
              h("div", { className: "busy-screen-card" },
                h("div", { className: "busy-screen-spinner", "aria-hidden": "true" }),
                h("div", { className: "busy-screen-text" }, busyMessage)
              )
            )
          : null,
        h(GroupEditorModal, { editor: state.groupEditor }),
        h(ConfirmModal, {
          dialog: state.confirmDialog,
          localProcessing: localConfirmBusy,
          onConfirm: () => {
            setLocalConfirmBusy(true);
            showBusyFeedback(TEXT.processing, 900);
            postAfterPaint("confirm_action", {});
          }
        })
      );
    }

    const rootElement = document.getElementById("root");
    if (!rootElement) {
      throw new Error("Root element #root was not found.");
    }

    post("js_trace", { stage: "bootstrap_start" });
    ReactDOM.createRoot(rootElement).render(h(App));
    post("js_trace", { stage: "bootstrap_complete" });
  } catch (error) {
    const message = reportError("bootstrap", error);
    showFatalError(message);
  }
})();
