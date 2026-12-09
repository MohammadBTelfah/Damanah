const mongoose = require("mongoose");
const Conversation = require("../models/Conversation");
const Message = require("../models/Message");
const Project = require("../models/Project");
const Notification = require("../models/Notification");

const same = (a, b) => a && b && String(a) === String(b);
const roleOf = (req) => (req.user?.role === "contractor" ? "contractor" : "client");
const other = (role) => (role === "client" ? "contractor" : "client");
const PAGE = 50;

// A contractor may talk about a project once they have an offer on it,
// the client sent it to them, or they are the project's contractor.
function contractorLinked(project, contractorId) {
  return (
    (project.offers || []).some((o) => same(o.contractor, contractorId)) ||
    (project.sharedWith || []).some((id) => same(id, contractorId)) ||
    same(project.contractor, contractorId) ||
    same(project.acceptedOffer?.contractor, contractorId)
  );
}

function isParticipant(conv, req) {
  return roleOf(req) === "client" ? same(conv.client, req.user._id) : same(conv.contractor, req.user._id);
}

function shape(conv, role) {
  const c = conv.toObject ? conv.toObject() : conv;
  const peer = role === "client" ? c.contractor : c.client;
  return {
    _id: c._id,
    project: c.project && c.project._id ? { _id: c.project._id, title: c.project.title, status: c.project.status } : c.project,
    peer: peer && peer._id ? { _id: peer._id, name: peer.name, profileImage: peer.profileImage || null, role: other(role) } : peer,
    lastMessage: c.lastMessage,
    unread: c.unread?.[role] || 0,
    updatedAt: c.updatedAt,
  };
}

const populateConv = (q) =>
  q.populate("project", "title status").populate("client", "name profileImage").populate("contractor", "name profileImage");

// GET /api/chats
exports.listMine = async (req, res) => {
  try {
    const role = roleOf(req);
    const list = await populateConv(Conversation.find({ [role]: req.user._id }).sort({ updatedAt: -1 }).limit(100));
    return res.json({ conversations: list.map((c) => shape(c, role)) });
  } catch (err) {
    console.error("chat listMine:", err);
    return res.status(500).json({ message: "Could not load messages" });
  }
};

// GET /api/chats/unread-count
exports.unreadCount = async (req, res) => {
  try {
    const role = roleOf(req);
    const [r] = await Conversation.aggregate([
      { $match: { [role]: new mongoose.Types.ObjectId(String(req.user._id)) } },
      { $group: { _id: null, n: { $sum: `$unread.${role}` } } },
    ]);
    return res.json({ count: r?.n || 0 });
  } catch (err) {
    console.error("chat unreadCount:", err);
    return res.status(500).json({ message: "Could not load unread count" });
  }
};

// POST /api/chats/open  { projectId, contractorId? }
// Client gives the contractor; a contractor opens their own conversation on the project.
exports.open = async (req, res) => {
  try {
    const role = roleOf(req);
    const project = await Project.findById(req.body.projectId).select("owner offers sharedWith contractor acceptedOffer title status");
    if (!project) return res.status(404).json({ message: "Project not found" });

    let contractorId;
    if (role === "client") {
      if (!same(project.owner, req.user._id)) return res.status(403).json({ message: "Not your project" });
      if (!req.body.contractorId) return res.status(400).json({ message: "Choose a contractor" });
      contractorId = req.body.contractorId;
    } else {
      contractorId = req.user._id;
    }
    if (!contractorLinked(project, contractorId)) {
      return res.status(403).json({
        message: role === "client"
          ? "You can message a contractor after they send an offer or you send them the project"
          : "You can message the client after you send an offer",
      });
    }

    const conv = await Conversation.findOneAndUpdate(
      { project: project._id, contractor: contractorId },
      { $setOnInsert: { project: project._id, contractor: contractorId, client: project.owner } },
      { upsert: true, new: true }
    );
    const full = await populateConv(Conversation.findById(conv._id));
    return res.json({ conversation: shape(full, role) });
  } catch (err) {
    console.error("chat open:", err);
    return res.status(500).json({ message: "Could not open the conversation" });
  }
};

// GET /api/chats/:id/messages?after=<iso>  (polling)  or  ?before=<iso>  (older page)
// Opening the conversation clears my unread count.
exports.messages = async (req, res) => {
  try {
    const role = roleOf(req);
    const conv = await populateConv(Conversation.findById(req.params.id));
    if (!conv || !isParticipant({ client: conv.client._id, contractor: conv.contractor._id }, req)) {
      return res.status(404).json({ message: "Conversation not found" });
    }

    const after = req.query.after ? new Date(String(req.query.after)) : null;
    const before = req.query.before ? new Date(String(req.query.before)) : null;
    const filter = { conversation: conv._id };
    let msgs;
    if (after && !isNaN(after)) {
      filter.createdAt = { $gt: after };
      msgs = await Message.find(filter).sort({ createdAt: 1 }).limit(200).lean();
    } else {
      if (before && !isNaN(before)) filter.createdAt = { $lt: before };
      msgs = (await Message.find(filter).sort({ createdAt: -1 }).limit(PAGE).lean()).reverse();
    }

    if (conv.unread?.[role]) {
      await Conversation.updateOne({ _id: conv._id }, { $set: { [`unread.${role}`]: 0 } }, { timestamps: false });
      conv.unread[role] = 0;
    }

    return res.json({
      conversation: shape(conv, role),
      messages: msgs.map((m) => ({ _id: m._id, senderRole: m.senderRole, text: m.text, createdAt: m.createdAt })),
      hasMore: !after && msgs.length === PAGE,
    });
  } catch (err) {
    console.error("chat messages:", err);
    return res.status(500).json({ message: "Could not load messages" });
  }
};

// POST /api/chats/:id/messages  { text }
exports.send = async (req, res) => {
  try {
    const role = roleOf(req);
    const conv = await Conversation.findById(req.params.id).populate("project", "title status");
    if (!conv || !isParticipant(conv, req)) return res.status(404).json({ message: "Conversation not found" });
    if (conv.project?.status === "cancelled") return res.status(409).json({ message: "This project was cancelled" });

    const msg = await Message.create({ conversation: conv._id, senderRole: role, sender: req.user._id, text: req.body.text });
    const peer = other(role);
    const wasUnread = conv.unread?.[peer] || 0;
    conv.lastMessage = { text: msg.text.slice(0, 140), senderRole: role, at: msg.createdAt };
    conv.unread[peer] = wasUnread + 1;
    await conv.save();

    // One notification per burst: only when the other side had nothing unread here
    if (!wasUnread) {
      await Notification.create({
        user: peer === "client" ? conv.client : conv.contractor,
        userModel: peer === "client" ? "Client" : "Contractor",
        title: `New message from ${req.user.name || (role === "client" ? "the client" : "the contractor")}`,
        body: `About "${conv.project?.title || "your project"}": ${msg.text.slice(0, 80)}`,
        type: "chat_message",
        projectId: conv.project?._id || null,
        conversationId: conv._id,
      }).catch(() => {});
    }

    return res.status(201).json({ message: { _id: msg._id, senderRole: msg.senderRole, text: msg.text, createdAt: msg.createdAt } });
  } catch (err) {
    console.error("chat send:", err);
    return res.status(500).json({ message: "Could not send the message" });
  }
};
