# Social Accountability Mesh

A decentralized accountability system built on Stacks blockchain that pairs users for mutual goal reinforcement through structured check-ins and controlled progress sharing.

## Overview

Social Accountability Mesh is a smart contract system designed to help users achieve their goals through mutual accountability partnerships. The platform coordinates weekly check-in sessions between accountability partners and provides granular control over progress visibility, allowing users to celebrate wins without feeling pressured to share struggles.

## Core Features

### 1. Check-In Scheduler
- **Weekly Accountability Calls**: Automated coordination of regular check-in sessions between paired users
- **Session Management**: Track scheduled, completed, and missed check-ins
- **Streak Tracking**: Monitor consistency and build accountability momentum
- **Partner Matching**: Connect users with compatible accountability partners

### 2. Progress Visibility Control
- **Selective Sharing**: Choose what progress to share publicly vs. privately with partners
- **Win Celebration**: Public sharing of achievements and milestones
- **Private Struggles**: Keep challenges confidential to reduce performance anxiety
- **Granular Permissions**: Fine-tuned control over who sees what aspects of your journey

## Smart Contracts

### check-in-scheduler.clar
Manages the scheduling and tracking of accountability check-in sessions between partners.

**Key Functions:**
- Partner pairing and management
- Check-in scheduling and completion tracking
- Streak calculation and rewards
- Session history and analytics

### progress-visibility-control.clar
Controls the visibility and sharing permissions for user progress and achievements.

**Key Functions:**
- Progress entry creation and management
- Visibility level configuration (public, partners-only, private)
- Achievement sharing and celebration
- Privacy-preserving progress tracking

## Architecture

The system uses two independent smart contracts that work together:
- **check-in-scheduler**: Handles the temporal and relational aspects of accountability
- **progress-visibility-control**: Manages data privacy and selective sharing

Both contracts operate independently without cross-contract calls, ensuring simplicity and gas efficiency.

## Use Cases

1. **Fitness Goals**: Track workouts and nutrition while sharing wins publicly
2. **Career Development**: Coordinate skill-building sessions with accountability partners
3. **Creative Projects**: Share completed work while keeping works-in-progress private
4. **Study Groups**: Schedule regular study check-ins with peer accountability
5. **Habit Formation**: Build consistent routines with partner support

## Privacy Philosophy

Social Accountability Mesh is built on the principle that effective accountability requires:
- **Transparency where it helps**: Public celebration of achievements
- **Privacy where it matters**: Confidential discussion of challenges
- **User control**: Individual choice over what to share and when

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet
- Node.js and npm

### Installation

```bash
# Clone the repository
git clone https://github.com/aaga88336-droid/Social-Accountability-Mesh.git

# Navigate to project directory
cd Social-Accountability-Mesh

# Install dependencies
npm install

# Run tests
clarinet test

# Check contracts
clarinet check
```

### Deployment

```bash
# Deploy to Devnet
clarinet integrate

# Deploy to Testnet (configure settings/Testnet.toml first)
clarinet deploy --testnet
```

## Contract Interaction Examples

### Creating an Accountability Partnership
```clarity
(contract-call? .check-in-scheduler create-partnership u1 u2)
```

### Scheduling a Check-In
```clarity
(contract-call? .check-in-scheduler schedule-checkin u1 u1234567890)
```

### Recording Progress with Visibility Control
```clarity
(contract-call? .progress-visibility-control add-progress 
  "Completed 5K run" 
  "public")
```

## Development

### Project Structure
```
Social-Accountability-Mesh/
├── contracts/
│   ├── check-in-scheduler.clar
│   └── progress-visibility-control.clar
├── tests/
│   ├── check-in-scheduler.test.ts
│   └── progress-visibility-control.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

### Testing

Run the full test suite:
```bash
clarinet test
```

Run specific contract tests:
```bash
clarinet test --filter check-in-scheduler
```

### Code Style

- Follow Clarity best practices
- Use descriptive variable and function names
- Include comprehensive error handling
- Document complex logic with comments

## Roadmap

- [ ] Phase 1: Core functionality (check-ins and visibility control)
- [ ] Phase 2: Reputation system based on consistency
- [ ] Phase 3: Goal templates and community challenges
- [ ] Phase 4: Token rewards for streak milestones
- [ ] Phase 5: Mobile app integration

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes with descriptive messages
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Security

This is experimental software. Use at your own risk. Always audit smart contracts before deploying to mainnet.

## Support

For questions, issues, or suggestions:
- Open an issue on GitHub
- Contact: aaga88336-droid@users.noreply.github.com

## Acknowledgments

Built with:
- Stacks Blockchain
- Clarity Smart Contract Language
- Clarinet Development Environment

---

**Note**: This project is part of the BlockSurvey ecosystem initiative to promote decentralized accountability and privacy-first progress tracking.
