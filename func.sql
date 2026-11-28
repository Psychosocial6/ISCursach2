CREATE OR REPLACE PROCEDURE register_application(
    p_tid INT, p_uid INT DEFAULT NULL, p_tmid INT DEFAULT NULL
)
LANGUAGE plpgsql AS $$
DECLARE
    t tournaments%ROWTYPE;
    v_now TIMESTAMP;
BEGIN
    SELECT * INTO t FROM tournaments WHERE id = p_tid FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tournament not found' USING ERRCODE = 'P1001';
    END IF;
    v_now := clock_timestamp()::timestamp;
    IF t.status <> 'REGISTRATION' OR v_now < t.reg_start_date OR v_now >= t.reg_end_date THEN
        RAISE EXCEPTION 'Registration is closed or has not started' USING ERRCODE = 'P2001';
    END IF;
    IF (p_uid IS NULL) = (p_tmid IS NULL) THEN
        RAISE EXCEPTION 'Specify exactly one participant' USING ERRCODE = 'P2003';
    END IF;
    IF (SELECT count(*) FROM tournament_applications
        WHERE tournament_id = p_tid AND status = 'APPROVED') >= t.max_participants THEN
        RAISE EXCEPTION 'Participants limit exceeded' USING ERRCODE = 'P2006';
    END IF;
    INSERT INTO tournament_applications
        (tournament_id, user_id, team_id, status, creation_date)
    VALUES (p_tid, p_uid, p_tmid, 'PENDING', v_now);
END;
$$;

CREATE OR REPLACE PROCEDURE moderate_application(p_app_id INT, p_approve BOOLEAN)
LANGUAGE plpgsql AS $$
DECLARE
    v_tid INT;
    v_status enum_status_applications;
    t tournaments%ROWTYPE;
BEGIN
    SELECT tournament_id INTO v_tid FROM tournament_applications WHERE id = p_app_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Application not found' USING ERRCODE = 'P2004';
    END IF;
    SELECT * INTO t FROM tournaments WHERE id = v_tid FOR UPDATE;
    SELECT status INTO v_status FROM tournament_applications
        WHERE id = p_app_id AND tournament_id = v_tid FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Application not found' USING ERRCODE = 'P2004';
    END IF;
    IF p_approve IS NULL THEN
        RAISE EXCEPTION 'Moderation decision is required' USING ERRCODE = 'P2003';
    END IF;
    IF t.status <> 'REGISTRATION' THEN
        RAISE EXCEPTION 'Applications can be moderated only before the tournament starts' USING ERRCODE = 'P2007';
    END IF;
    IF v_status <> 'PENDING' THEN
        RAISE EXCEPTION 'Application was already moderated' USING ERRCODE = 'P2005';
    END IF;
    IF p_approve AND (SELECT count(*) FROM tournament_applications
        WHERE tournament_id = v_tid AND status = 'APPROVED') >= t.max_participants THEN
        RAISE EXCEPTION 'Participants limit exceeded' USING ERRCODE = 'P2006';
    END IF;
    UPDATE tournament_applications SET status =
        CASE WHEN p_approve THEN 'APPROVED' ELSE 'REJECTED' END::enum_status_applications
        WHERE id = p_app_id;
END;
$$;

CREATE OR REPLACE PROCEDURE set_tournament_status(
    p_tid INT,
    p_new enum_status_tournaments
)
LANGUAGE plpgsql AS $$
DECLARE
    cur enum_status_tournaments;
BEGIN
    SELECT status INTO cur
    FROM tournaments
    WHERE id = p_tid
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tournament with id % not found', p_tid
            USING ERRCODE = 'P1001';
    END IF;

    IF p_new IS NULL THEN
        RAISE EXCEPTION 'Tournament status cannot be null'
            USING ERRCODE = 'P1003';
    END IF;


    IF NOT (
        (cur = 'DRAFT' AND p_new IN ('REGISTRATION', 'CANCELLED')) OR
        (cur = 'REGISTRATION' AND p_new IN ('ONGOING', 'CANCELLED')) OR
        (cur = 'ONGOING' AND p_new IN ('FINISHED', 'CANCELLED'))
    ) THEN
        RAISE EXCEPTION 'Cannot change status from % to %', cur, p_new
            USING ERRCODE = 'P1002';
    END IF;

    IF p_new = 'ONGOING' AND (SELECT count(*) FROM tournament_applications
        WHERE tournament_id = p_tid AND status = 'APPROVED') < 2 THEN
        RAISE EXCEPTION 'At least two approved participants are required to start' USING ERRCODE = 'P2009';
    END IF;

    UPDATE tournaments
    SET status = p_new
    WHERE id = p_tid;

END;
$$;
