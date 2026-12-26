module anomalous.warrant

# Opening the warrant dimension.
#
# THE NAMES BEHIND THE NUMBERS. A program on Anomalous is refused by the
# permission system far more often than it calls into it, so what a developer
# needs from this dimension is not a way to ask -- that is `anomalous.rite` --
# but the vocabulary to say what it is asking, and to read what came back.
#
# ## Why this dimension exists at all
#
# The rite manifest describes the permission surface a program will touch:
# `port_declare` names what everything leaving a port is labelled with, and
# `endpoint_receive` states what a value is wanted for. The Ny proof host
# provides the link operations. Only the supervisor provisions the rules.
#
# exec-anomalous ADR 0175 records the consequence of that plainly, as a risk
# rather than a detail: **purposes are opaque numbers to the kernel, and a layer
# above that names them wrongly produces rules that read correctly and mean
# something else.** This dimension is that layer. If the names live anywhere but
# one published place, every program binds its own and the rules drift apart
# while every one of them still compiles.
#
# So: no numbers in a program, ever. A program says `consequence_outward`, not
# 3. The numbers are ours and they will move -- the rite dimension says the same
# about operation numbers and payload kinds, for the same reason.
#
# ## What it does not do
#
# It does not decide anything. The kernel enforces and the policy above the
# kernel decides; a declaration cannot soften a refusal and nothing here tries
# to. A program that reads a verdict is reading somebody else's answer.

# --- The five links --------------------------------------------------------
#
# Authority is checked at EVERY LINK of a transaction, not once at its edge.
# Five links, each a distinct question asked of distinct evidence, and NONE
# IMPLYING ANOTHER. A system that answers once at admission secures nothing that
# happens after admission -- which, in a workspace assembled from pieces
# different vendors wrote, is everything.
#
# They are published as names because a refusal has to be able to say which
# question it answered. "Refused" tells a developer nothing; "refused at
# connect" tells them the person never allowed these two things to be joined.

# 1. May this module offer this at all? Asked at admission and on every
#    declaration.
pub const link_expose: i64 = 0
# 2. May this leave the module? An export port is a hole in an application's side.
pub const link_emit: i64 = 1
# 3. May this flow from here to there?
#
#    The interesting one. Neither vendor knows about the other, so neither can
#    have agreed -- the person did, and the host makes that specific. This is the
#    link that makes composition safe to offer: a kit whose pieces anybody can
#    connect is only shippable if the connection itself is what gets authorized.
pub const link_connect: i64 = 2
# 4. Does the data itself permit this, wherever it has got to?
pub const link_use: i64 = 3
# 5. May this actor do it unattended? Asked last, and separately, on purpose.
pub const link_act: i64 = 4
pub const link_count: i64 = 5

pub fn link_name(link: i64) -> text
    if link == link_expose then
        return "expose"
    end if
    if link == link_emit then
        return "emit"
    end if
    if link == link_connect then
        return "connect"
    end if
    if link == link_use then
        return "use"
    end if
    if link == link_act then
        return "act"
    end if
    return "unknown"
end fn

# --- The six consequences --------------------------------------------------
#
# What an operation costs IF IT IS WRONG. Not a trust level and not a severity:
# a question about REVERSIBILITY AND REACH, which is what actually decides
# whether something should happen with nobody present.
#
# A program declares the consequence of what it is about to do. Declaring too
# low is the one lie this vocabulary makes easy, and it is checked above the
# kernel rather than here -- but a program that declares honestly gets predictable
# answers, and one that does not gets refused in ways its author will not
# understand.

# Changes the arrangement. Undoable, local, visible the instant it happens.
pub const consequence_arrangement: i64 = 0
# Changes a preference. Persists, affects only this surface, easily put back.
pub const consequence_preference: i64 = 1
# Runs code, or starts something that runs code.
pub const consequence_execute: i64 = 2
# Leaves the machine, or is seen by somebody else. Cannot be taken back.
pub const consequence_outward: i64 = 3
# Destroys something a person would have to recreate by hand.
pub const consequence_destructive: i64 = 4
# Takes the person's attention away from what they chose to be doing.
#
# THE SIXTH, and the first that is not about damage. By the letter of the first
# five an interruption is `arrangement` word for word -- undoable, local,
# instantly visible, and it runs no code -- so without its own word an unattended
# agent could seize somebody's screen as freely as it can move a card.
#
# What the first five measure is what a change costs to PUT BACK. This one
# measures something else: it costs nothing to put back and takes something that
# cannot be returned, which is the person's place in their own work. An agent
# that may interrupt whenever it judges the matter important is an agent people
# learn to distrust, and then an agent whose genuinely urgent interruption is
# ignored along with the rest.
pub const consequence_interrupt: i64 = 5
pub const consequence_count: i64 = 6

pub fn consequence_name(consequence: i64) -> text
    if consequence == consequence_arrangement then
        return "arrangement"
    end if
    if consequence == consequence_preference then
        return "preference"
    end if
    if consequence == consequence_execute then
        return "execute"
    end if
    if consequence == consequence_outward then
        return "outward"
    end if
    if consequence == consequence_destructive then
        return "destructive"
    end if
    if consequence == consequence_interrupt then
        return "interrupt"
    end if
    return "unknown"
end fn

# What an unattended actor may do without being asked.
#
# PUBLISHED SO A PROGRAM CAN PREDICT ITS OWN REFUSAL rather than discover it. A
# program that knows an unattended agent cannot execute can offer to queue the
# work until somebody is present, which is a far better experience than a
# refusal the user has to interpret.
#
# Arrangement and preference: yes, they are visible and reversible, and refusing
# them would make an agent useless at the one job it is most obviously for.
# Execute, outward and destructive: no, because noticing afterwards does not undo
# them. Interrupt: no, for the opposite reason -- noticing IS the entire effect.
#
# The first five match the kernel's act policy. Interrupt is an additional
# kit-level precaution. Unknown consequences also default to false. Only
# the system can grant authority.
pub fn unattended_may(consequence: i64) -> bool
    if consequence == consequence_arrangement then
        return true
    end if
    if consequence == consequence_preference then
        return true
    end if
    return false
end fn

# --- Reading a verdict -----------------------------------------------------
#
# EVERY VERDICT CARRIES A REASON, FOR A GRANT AS MUCH AS FOR A REFUSAL. A
# permission system nobody can read is a permission system nobody supervises,
# and supervision is the entire reason to have one.
#
# A program should show `because` to the person rather than inventing its own
# wording. The sentence was written to be read by whoever is sitting there, and
# a program that replaces it with "permission denied" has thrown away the only
# part of the answer that helps.

# A local view populated by the caller. The source of a verdict must supply
# grantable explicitly. A remedy alone does not establish grantability.
pub struct Verdict
    allowed: bool
    # Why, in a sentence a person can read. Never empty.
    because: text
    # What would make this allowed: a grant to request, a conversion to apply, a
    # person to ask. Empty when there is no answer to that question.
    remedy: text
    # Whether a PERSON COULD GRANT THIS NOW.
    #
    # The distinction a program most needs and most often gets wrong: `false`
    # means refused by policy, `true` means refused by absence -- and absence is a
    # thing somebody can fix. A program that treats the two alike either nags
    # about a dead end or gives up at a door.
    grantable: bool
end struct

pub fn is_allowed(verdict: Verdict) -> bool
    return verdict.allowed
end fn

# Refused, but somebody could allow it. Offer the remedy; do not retry.
pub fn is_grantable(verdict: Verdict) -> bool
    if verdict.allowed then
        return false
    end if
    return verdict.grantable
end fn

# --- Attendance ------------------------------------------------------------
#
# Whether a person can see what is happening and stop it. It predicts the right
# answer better than any trust score and it is a fact rather than an opinion --
# which is why most of the policy hangs on this one bit rather than on which
# model is asking or how much it is trusted.
#
# ATTENDANCE ALONE IS NOT A SECURITY BOUNDARY. Whether somebody is watching is a
# fact the system is TOLD. That makes it the right input for deciding what an
# agent should do by default, and the wrong last line of defence for an operation
# that matters. Use it to choose behaviour; do not make it the only thing between
# an agent and something that cannot be undone.
#
# Stated here rather than left to be inferred, because a developer who reads
# "unattended agents may not execute" and stops there has been told a true thing
# and may take from it a guarantee this system does not make.
pub const actor_person: i64 = 0
pub const actor_agent: i64 = 1
# The system itself: restoring an arrangement, migrating, cleaning up. A program
# is never this, and a program that claims to be is making a claim it cannot
# support.
pub const actor_host: i64 = 2
