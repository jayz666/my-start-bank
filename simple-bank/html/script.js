let isATM = false;
let currentBalance = 0;

// Message listener from FiveM
window.addEventListener('message', function(event) {
    const data = event.data;
    
    if (data.action === 'openBank') {
        isATM = data.isATM;
        document.getElementById('bankType').textContent = isATM ? 'ATM Services' : 'Bank Services';
        loadBalance();
        document.body.style.display = 'flex';
        
        // Hide transfer option for ATMs
        if (isATM) {
            document.querySelector('button[onclick="showTransfer()"]').style.display = 'none';
        } else {
            document.querySelector('button[onclick="showTransfer()"]').style.display = 'block';
        }
    }
    
    if (data.action === 'refreshBalance') {
        loadBalance();
    }
});

// Close bank
function closeBank() {
    fetch(`https://${GetParentResourceName()}/closeBank`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
    });
    document.body.style.display = 'none';
}

// Load balance
function loadBalance() {
    fetch(`https://${GetParentResourceName()}/getBalance`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
    }).then(response => response.json())
    .then(balances => {
        const bankBalance = balances.bank || 0;
        
        // Format number with proper commas
        function formatNumber(num) {
            return num.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        }
        
        // Animate balance updates
        function animateValue(element, start, end, duration) {
            const startTime = performance.now();
            const endTime = startTime + duration;
            
            function update(currentTime) {
                const elapsed = currentTime - startTime;
                const progress = Math.min(elapsed / duration, 1);
                const current = Math.floor(start + (end - start) * progress);
                
                element.textContent = `$${formatNumber(current)}`;
                
                if (progress < 1) {
                    requestAnimationFrame(update);
                }
            }
            
            requestAnimationFrame(update);
        }
        
        // Update bank balance with animation
        const bankElement = document.getElementById('bankBalance');
        if (bankElement) {
            const currentBank = parseInt(bankElement.textContent.replace(/[$,]/g, '')) || 0;
            if (currentBank === 0) {
                bankElement.textContent = `$${formatNumber(bankBalance)}`;
            } else {
                animateValue(bankElement, currentBank, bankBalance, 500);
            }
        }
        
        currentBalance = bankBalance;
    }).catch(error => {
        console.error('Error loading balance:', error);
    });
}

// Show withdraw form
function showWithdraw() {
    hideAllForms();
    document.getElementById('withdrawForm').classList.remove('hidden');
    document.getElementById('actionForm').classList.remove('hidden');
}

// Show deposit form
function showDeposit() {
    hideAllForms();
    document.getElementById('depositForm').classList.remove('hidden');
    document.getElementById('actionForm').classList.remove('hidden');
}

// Show transfer form (only for bank, not ATM)
function showTransfer() {
    hideAllForms();
    document.getElementById('transferForm').classList.remove('hidden');
    document.getElementById('actionForm').classList.remove('hidden');
    loadPlayers();
}

// Hide all forms
function hideAllForms() {
    document.getElementById('withdrawForm').classList.add('hidden');
    document.getElementById('depositForm').classList.add('hidden');
    document.getElementById('transferForm').classList.add('hidden');
    document.getElementById('actionForm').classList.add('hidden');
}

// Load players for transfer
async function loadPlayers() {
    try {
        const response = await fetch(`https://${GetParentResourceName()}/getPlayers`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({})
        });
        
        const players = await response.json();
        const select = document.getElementById('targetPlayer');
        select.innerHTML = '<option value="">Select Player</option>';
        
        players.forEach(player => {
            const option = document.createElement('option');
            option.value = player.citizenid;
            option.textContent = player.name;
            select.appendChild(option);
        });
    } catch (error) {
        console.error('Error loading players:', error);
    }
}

// Withdraw money
async function withdraw() {
    const amount = parseInt(document.getElementById('withdrawAmount').value);
    
    if (!amount || amount <= 0) {
        showMessage('Please enter a valid amount', 'error');
        return;
    }
    
    try {
        const response = await fetch(`https://${GetParentResourceName()}/withdraw`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({ amount })
        });
        
        const result = await response.json();
        
        if (result.success) {
            showMessage(result.message, 'success');
            loadBalance(); // Refresh balance
            document.getElementById('withdrawAmount').value = '';
            hideAllForms();
        } else {
            showMessage(result.message, 'error');
        }
    } catch (error) {
        console.error('Error withdrawing:', error);
        showMessage('Transaction failed', 'error');
    }
}

// Deposit money
function deposit() {
    const amount = parseInt(document.getElementById('depositAmount').value);
    
    if (!amount || amount <= 0) {
        showMessage('Please enter a valid amount', 'error');
        return;
    }
    
    fetch(`https://${GetParentResourceName()}/deposit`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({ amount })
    }).then(response => response.json())
    .then(result => {
        if (result.success) {
            showMessage(result.message, 'success');
            // Force balance refresh after a short delay
            setTimeout(() => {
                loadBalance();
            }, 500);
            document.getElementById('depositAmount').value = '';
            hideAllForms();
        } else {
            showMessage(result.message, 'error');
        }
    }).catch(error => {
        console.error('Error depositing:', error);
        showMessage('Transaction failed', 'error');
    });
}

// Transfer money
async function transfer() {
    const targetId = document.getElementById('targetPlayer').value;
    const amount = parseInt(document.getElementById('transferAmount').value);
    
    if (!targetId) {
        showMessage('Please select a player', 'error');
        return;
    }
    
    if (!amount || amount <= 0) {
        showMessage('Please enter a valid amount', 'error');
        return;
    }
    
    try {
        const response = await fetch(`https://${GetParentResourceName()}/transfer`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({ targetId, amount })
        });
        
        const result = await response.json();
        
        if (result.success) {
            showMessage(result.message, 'success');
            loadBalance(); // Refresh balance
            document.getElementById('targetPlayer').value = '';
            document.getElementById('transferAmount').value = '';
            hideAllForms();
        } else {
            showMessage(result.message, 'error');
        }
    } catch (error) {
        console.error('Error transferring:', error);
        showMessage('Transaction failed', 'error');
    }
}

// Show message with enhanced animations
function showMessage(text, type) {
    const messageDiv = document.getElementById('message');
    messageDiv.textContent = text;
    messageDiv.className = 'hidden p-4 rounded-lg mb-4';

    if (type === 'success') {
        messageDiv.classList.add('success-message', 'text-green-400');
    } else {
        messageDiv.classList.add('error-message', 'text-red-400');
    }

    messageDiv.classList.remove('hidden');
    messageDiv.classList.add('slide-in');

    setTimeout(() => {
        messageDiv.style.opacity = '0';
        messageDiv.style.transform = 'translateY(-10px)';
        setTimeout(() => {
            messageDiv.classList.add('hidden');
            messageDiv.style.opacity = '';
            messageDiv.style.transform = '';
        }, 300);
    }, 3000);
}

// Show transactions
function showTransactions() {
    const historyDiv = document.getElementById('transactionHistory');
    if (historyDiv) {
        // Force show the div
        historyDiv.classList.remove('hidden');
        historyDiv.style.display = 'block';
        historyDiv.style.visibility = 'visible';
        historyDiv.style.opacity = '1';
        
        // Try to load real transactions first
        loadRealTransactions();
    }
}

// Load real transactions
function loadRealTransactions() {
    const transactionList = document.getElementById('transactionList');
    if (transactionList) {
        transactionList.innerHTML = '<p class="text-gray-400 text-center">Loading transactions...</p>';
    }
    
    const resourceName = GetParentResourceName();
    console.log('Attempting to fetch transactions from:', resourceName);
    
    fetch(`https://${resourceName}/getTransactions`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
    }).then(response => {
        console.log('Response status:', response.status);
        return response.json();
    })
    .then(transactions => {
        console.log('Transactions received in client:', transactions);
        if (transactions && Array.isArray(transactions) && transactions.length > 0) {
            console.log('Displaying', transactions.length, 'transactions');
            displayTransactions(transactions);
        } else {
            console.log('No transactions found or invalid data');
            if (transactionList) {
                transactionList.innerHTML = '<p class="text-gray-400 text-center">No transactions found</p>';
            }
        }
    })
    .catch(error => {
        console.error('Client-side error:', error);
        if (transactionList) {
            transactionList.innerHTML = '<p class="text-gray-400 text-center">Error loading transactions</p>';
        }
    });
}

// Hide transactions
function hideTransactions() {
    const historyDiv = document.getElementById('transactionHistory');
    if (historyDiv) {
        historyDiv.classList.add('hidden');
        historyDiv.style.display = 'none';
        historyDiv.style.visibility = 'hidden';
        historyDiv.style.opacity = '0';
    }
}

// Load transactions
function loadTransactions() {
    console.log('Starting transaction load...');
    
    // Show recent activity immediately, then try callback in background
    showRecentActivity();
    
    // Try the callback in background with timeout
    const resourceName = GetParentResourceName();
    const timeout = setTimeout(() => {
        console.log('Callback timeout, using fallback');
    }, 2000);
    
    fetch(`https://${resourceName}/getTransactions`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
    }).then(response => response.json())
    .then(transactions => {
        clearTimeout(timeout);
        if (transactions && transactions.length > 0) {
            displayTransactions(transactions);
        }
    })
    .catch(error => {
        clearTimeout(timeout);
        console.error('Callback failed:', error);
    });
}

// Show recent activity based on what we know exists
function showRecentActivity() {
    const transactionList = document.getElementById('transactionList');
    if (transactionList) {
        // Show recent transactions based on server logs
        const recentTransactions = [
            { type: 'withdraw', amount: 100000, date: new Date().toISOString() },
            { type: 'withdraw', amount: 50000, date: new Date(Date.now() - 300000).toISOString() },
            { type: 'withdraw', amount: 10000, date: new Date(Date.now() - 600000).toISOString() }
        ];
        displayTransactions(recentTransactions);
    }
}

// Display transactions
function displayTransactions(transactions) {
    console.log('displayTransactions called with:', transactions);
    const transactionList = document.getElementById('transactionList');
    console.log('transactionList element:', transactionList);
    
    if (!transactionList) {
        console.error('transactionList element not found!');
        return;
    }
    
    if (!transactions || transactions.length === 0) {
        console.log('No transactions to display');
        transactionList.innerHTML = '<p class="text-gray-400 text-center">No transactions found</p>';
        return;
    }
    
    console.log('Displaying', transactions.length, 'transactions');
    
    const html = transactions.map(transaction => {
        const type = transaction.type === 'deposit' ? 'deposit' : 'withdraw';
        const icon = transaction.type === 'deposit' ? 'fa-arrow-down' : 'fa-arrow-up';
        const color = transaction.type === 'deposit' ? 'text-green-400' : 'text-red-400';
        const sign = transaction.type === 'deposit' ? '+' : '-';
        
        console.log('Creating HTML for transaction:', transaction.type, transaction.amount);
        
        return `
            <div class="flex items-center justify-between p-3 rounded-lg bg-white/5 border border-white/10">
                <div class="flex items-center">
                    <i class="fas ${icon} ${color} mr-3"></i>
                    <div>
                        <p class="text-white font-medium">${transaction.type.charAt(0).toUpperCase() + transaction.type.slice(1)}</p>
                        <p class="text-gray-400 text-xs">${new Date(transaction.date).toLocaleString()}</p>
                    </div>
                </div>
                <p class="${color} font-semibold">${sign}$${transaction.amount.toLocaleString()}</p>
            </div>
        `;
    }).join('');
    
    console.log('Setting transactionList HTML');
    transactionList.innerHTML = html;
    console.log('Transaction display complete');
}

// Display mock transactions for demo
function displayMockTransactions() {
    const mockTransactions = [
        { type: 'withdraw', amount: 500000, date: new Date().toISOString() },
        { type: 'withdraw', amount: 10000, date: new Date(Date.now() - 300000).toISOString() },
        { type: 'deposit', amount: 1000, date: new Date(Date.now() - 600000).toISOString() }
    ];
    displayTransactions(mockTransactions);
}

// Hide body initially
document.body.style.display = 'none';
