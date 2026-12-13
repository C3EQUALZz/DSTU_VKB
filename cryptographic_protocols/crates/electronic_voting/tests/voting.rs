use electronic_voting::{
    application::{ManualKey, VotingError, VotingSession},
    domain::ballot::{self, BallotError, Choice, Counts, EncryptedBallot, MAX_VOTERS, Tally},
};
use num_bigint::BigUint;
use rand::{SeedableRng, rngs::StdRng};

#[test]
fn simulates_and_verifies_every_ballot_at_the_roster_limits() {
    let mut rng = StdRng::seed_from_u64(2026);
    for total in [1, MAX_VOTERS] {
        let session = VotingSession::simulate(total, &mut rng).unwrap();
        let election = session.election();
        let tally = election.tally().unwrap();
        let mut votes = [0; 3];
        assert_eq!(session.simulation().len(), total as usize);
        assert_eq!(election.ballots().len(), total as usize);
        for (vote, ballot) in session.simulation().iter().zip(election.ballots()) {
            assert_eq!(vote.voter_id, ballot.voter_id);
            assert_eq!(vote.proof.challenge, vote.proof.recovered);
            assert_eq!(vote.receipt.encrypted, ballot.ciphertext);
            votes[(vote.receipt.code - 1) as usize] += 1;
        }
        assert_eq!(tally.counts.abstained, votes[0]);
        assert_eq!(tally.counts.votes_for, votes[1]);
        assert_eq!(tally.counts.against, votes[2]);
        assert!(
            election
                .verify()
                .unwrap()
                .checks
                .iter()
                .all(|check| check.passed)
        );
    }

    for total in [0, MAX_VOTERS + 1] {
        assert!(matches!(
            VotingSession::simulate(total, &mut rng),
            Err(VotingError::RosterSize)
        ));
    }
}

#[test]
fn counts_the_example_and_rejects_a_modified_publication() {
    let mut rng = StdRng::seed_from_u64(4);
    let mut session = VotingSession::demo(&mut rng).unwrap();
    assert!(matches!(
        session.cast(1, Choice::For, Some(5), &mut rng),
        Err(VotingError::AuthenticationRequired)
    ));

    for (id, choice, mask, ciphertext) in [
        (1, Choice::For, 5, 16_642u32),
        (2, Choice::Against, 7, 66_133),
        (3, Choice::Abstain, 11, 51_995),
    ] {
        let proof = session.authenticate(id, &mut rng).unwrap();
        assert_eq!(proof.challenge, proof.recovered);
        assert_eq!(
            session
                .cast(id, choice, Some(mask), &mut rng)
                .unwrap()
                .encrypted,
            BigUint::from(ciphertext)
        );
        assert!(matches!(
            session.cast(id, choice, Some(mask), &mut rng),
            Err(VotingError::AlreadyVoted)
        ));
    }

    session.close().unwrap();
    let election = session.election();
    let tally = election.tally().unwrap();
    assert_eq!(
        tally.counts,
        Counts {
            votes_for: 1,
            against: 1,
            abstained: 1
        }
    );
    assert_eq!(tally.control, BigUint::from(385u32));

    let report = ballot::verify(election.public_key(), election.ballots(), tally);
    assert_eq!(report.reconstructed, BigUint::from(2310u32));
    assert_eq!(report.encrypted_product, BigUint::from(38574u32));
    assert!(report.checks.iter().all(|check| check.passed));

    let tampered = Tally {
        counts: Counts {
            votes_for: 0,
            against: 2,
            abstained: 1,
        },
        control: tally.control.clone(),
    };
    let report = ballot::verify(election.public_key(), election.ballots(), &tampered);
    assert_ne!(report.encrypted_product, report.encrypted_reconstruction);

    let mut duplicate = election.ballots().to_vec();
    duplicate[1] = EncryptedBallot {
        voter_id: duplicate[0].voter_id,
        ciphertext: duplicate[1].ciphertext.clone(),
    };
    let report = ballot::verify(election.public_key(), &duplicate, tally);
    assert!(report.checks.iter().any(|check| !check.passed));

    assert!(matches!(
        session.authenticate(1, &mut rng),
        Err(VotingError::Closed)
    ));
}

#[test]
fn rejects_wrapping_the_product_and_accepts_a_retry_after_an_invalid_mask() {
    let mut rng = StdRng::seed_from_u64(17);
    let names = ["Anna", "Ivan", "Maria", "Dmitry"]
        .map(String::from)
        .to_vec();
    let manual = ManualKey {
        p: BigUint::from(257u32),
        q: BigUint::from(263u32),
        e: BigUint::from(17u32),
    };
    assert!(matches!(
        VotingSession::new(&names, Some(manual), 13, &mut rng),
        Err(VotingError::Ballot(BallotError::InsufficientModulus { .. }))
    ));

    let mut session = VotingSession::demo(&mut rng).unwrap();
    assert!(matches!(
        session.close(),
        Err(VotingError::Ballot(BallotError::Empty))
    ));
    session.authenticate(2, &mut rng).unwrap();
    assert!(matches!(
        session.cast(2, Choice::Abstain, Some(9), &mut rng),
        Err(VotingError::Ballot(BallotError::InvalidMask(13)))
    ));
    session.cast(2, Choice::Abstain, None, &mut rng).unwrap();
    session.close().unwrap();
    assert_eq!(session.election().tally().unwrap().counts.abstained, 1);
}
