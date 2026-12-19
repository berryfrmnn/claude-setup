// Example scenarios: one positive, one negative, one edge, each mapped to a task AC.
// Run: node example/invite.e2e.mjs <report-folder>   then: node build-report.mjs <report-folder>
import { writeFileSync, mkdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { runScenario } from '../recorder.mjs';
import { startDemo } from './demo-app.mjs';

const out = resolve(process.argv[2] ?? './example-report');
mkdirSync(out, { recursive: true });
const app = await startDemo();
const fresh = `demo-invite-${Date.now().toString().slice(-6)}@yopmail.com`;

const form = (S) => ({
  email: S.page.getByLabel('Email'),
  role: S.page.getByLabel('Role'),
  send: S.page.getByRole('button', { name: 'Send invite' }),
});

await runScenario({ id: '01', slug: 'invite-member', title: 'Invite a member by email', type: 'positive', out, baseURL: app.url }, async (S) => {
  await S.step('Open the team page', { expected: 'The invite form and the pending list are shown.', ac: ['TASK-101#AC1'] }, async () => {
    await S.page.goto('/');
    await S.page.getByRole('heading', { name: 'Team members' }).waitFor();
    return 'Form and pending list are visible.';
  });
  await S.step('Fill email and role, then send', { expected: 'A success message names the invited email.', ac: ['TASK-101#AC1'] }, async () => {
    const f = form(S);
    await S.act(f.email, 'type', fresh);
    await S.act(f.role, 'select', 'editor');
    await S.act(f.send);
    return (await S.page.getByRole('status').innerText()).trim();
  });
  await S.step('The invite appears in the pending list', { expected: 'The new email is listed with the chosen role.', ac: ['TASK-101#AC2'] }, async () => {
    await S.page.getByText(`${fresh} (editor)`).waitFor();
    return `${fresh} (editor) is listed.`;
  });
});

await runScenario({ id: '02', slug: 'invite-invalid-email', title: 'Reject an invalid email', type: 'negative', out, baseURL: app.url }, async (S) => {
  await S.step('Send the form with a malformed email', { expected: 'The API answers 422 and the page shows a validation error. Nothing is added to the list.', ac: ['TASK-101#AC3'], expectStatus: [422] }, async () => {
    await S.page.goto('/');
    const before = await S.page.locator('#list li').count();
    const f = form(S);
    await S.act(f.email, 'type', 'not-an-email');
    await S.act(f.send);
    const text = (await S.page.getByRole('alert').innerText()).trim();
    if ((await S.page.locator('#list li').count()) !== before) throw new Error('The list changed after a rejected invite');
    return `Error shown: "${text}". List unchanged (${before} rows).`;
  });
});

await runScenario({ id: '03', slug: 'invite-duplicate', title: 'Reject a duplicate invite', type: 'negative', out, baseURL: app.url }, async (S) => {
  await S.step('Invite an email that already has a pending invite', { expected: 'The API answers 409 and the page explains that an invite is already pending.', ac: ['TASK-101#AC3'], expectStatus: [409] }, async () => {
    await S.page.goto('/');
    const f = form(S);
    await S.act(f.email, 'type', 'demo-invite-taken@yopmail.com');
    await S.act(f.send);
    return (await S.page.getByRole('alert').innerText()).trim();
  });
});

await runScenario({ id: '04', slug: 'invite-mobile-375', title: 'Invite form at 375px width', type: 'edge', out, baseURL: app.url, viewport: { width: 375, height: 812 } }, async (S) => {
  await S.step('Open the team page on a phone-sized viewport', { expected: 'No horizontal scroll, the send button is fully visible.', ac: ['TASK-101#AC1'] }, async () => {
    await S.page.goto('/');
    const overflow = await S.page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    if (overflow > 0) throw new Error(`Horizontal scroll of ${overflow}px`);
    await form(S).send.waitFor();
    return 'No horizontal scroll at 375px.';
  });
});

app.close();

// report.json: the meta the report builder needs. In real work the tasks and ACs are copied from the tracker as written.
writeFileSync(join(out, 'report.json'), JSON.stringify({
  title: 'Invite team member (example)',
  summary: 'Example report produced by the bundled demo app. It shows the standard shape: AC coverage, a video with chapters per scenario, a screenshot per step.',
  environment: 'local demo app', date: new Date().toISOString().slice(0, 10), build: 'example', tester: 'agent', evidence: fresh,
  tasks: [{ id: 'TASK-101', title: 'Invite team member by email', url: '', ac: [
    'An admin can invite a member by entering an email and a role.',
    'The invited email appears in the pending list with its role.',
    'An invalid or already invited email is rejected with a clear message.',
    'The invite expires after 7 days.',
  ] }],
  branches: [
    { role: 'feature', name: 'feat/team-invite' },
    { role: 'dev', name: 'team-invite-devv2' },
    { role: 'staging', name: 'team-invite-staging' },
  ],
  attention: [
    { audience: 'Tech lead', level: 'blocker', title: 'AC4 (invite expires after 7 days) has no scenario', detail: 'Expiry was not exercised, so it is unproven.', action: 'Add a scenario with a backdated invite before release.' },
    { audience: 'VP / CTO', level: 'decision', title: 'One index is needed on production', detail: 'Duplicate check scans the table without it.', action: 'Approve and schedule the index before the feature flag opens.' },
    { audience: 'Stakeholder', level: 'info', title: 'Bulk invite is out of scope', detail: 'Admins invite one email at a time in this release.', action: 'None.' },
  ],
  agentDecisions: [
    { title: 'Invites expire after 7 days', reason: 'The task says "expires" without a number; 7 days matches the password reset link.', alternative: '3 days', impact: 'Pending invites stay valid for a week.', reverse: 'Change INVITE_TTL_DAYS, no migration needed.', action: 'confirm' },
    { title: 'Duplicate invite returns 409 instead of resending the email', reason: 'Resending silently would let anyone trigger repeated emails to one address.', alternative: 'Resend the existing invite', impact: 'Admin must revoke, then invite again.', reverse: 'One branch in the invite handler.', action: 'decide' },
    { title: 'Reused the existing email sender', reason: 'No new service to run or monitor.', alternative: 'A separate notification service', impact: 'None for users.', reverse: 'Not needed.', action: 'none' },
  ],
  indexes: [
    { table: 'invitations', index: '(team_id, email, status)', query: 'Duplicate check when sending an invite', dev: 'exists', staging: 'requested', production: 'needed', owner: 'Infra team' },
    { table: 'invitations', index: '(token_hash) unique', query: 'Accepting an invite by token', dev: 'exists', staging: 'exists', production: 'needed', owner: 'Infra team' },
  ],
  indexDoc: 'docs/db-index/team-invite.md',
  regressions: [],
}, null, 2));
console.log(`Results in ${out}. Now run: node build-report.mjs ${out}`);
