package com.skillpilot.banking;

import java.math.BigDecimal;
import java.sql.CallableStatement;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Types;

/**
 * Executes a transfer in a SERIALIZABLE transaction.
 * The stored procedure performs the balance changes and writes the audit row.
 */
public class TransferService {

    public void transfer(long fromAccount, long toAccount, BigDecimal amount) throws SQLException {
        validate(fromAccount, toAccount, amount);

        try (Connection connection = DatabaseConnection.open()) {
            int previousIsolation = connection.getTransactionIsolation();
            boolean previousAutoCommit = connection.getAutoCommit();

            try {
                connection.setTransactionIsolation(Connection.TRANSACTION_SERIALIZABLE);
                connection.setAutoCommit(false);

                try (CallableStatement statement =
                             connection.prepareCall("{CALL transfer_funds(?, ?, ?)}")) {
                    statement.setLong(1, fromAccount);
                    statement.setLong(2, toAccount);
                    statement.setBigDecimal(3, amount);
                    statement.execute();
                }

                connection.commit();
                System.out.println("Transfer successful. Audit entry committed.");
            } catch (SQLException | RuntimeException exception) {
                rollbackQuietly(connection, exception);
                throw exception;
            } finally {
                // Restore connection settings before it is closed.
                try {
                    connection.setAutoCommit(previousAutoCommit);
                    connection.setTransactionIsolation(previousIsolation);
                } catch (SQLException restoreException) {
                    System.err.println("Warning: could not restore JDBC settings: "
                            + restoreException.getMessage());
                }
            }
        }
    }

    private static void validate(long fromAccount, long toAccount, BigDecimal amount) {
        if (fromAccount <= 0 || toAccount <= 0) {
            throw new IllegalArgumentException("Account IDs must be positive.");
        }
        if (fromAccount == toAccount) {
            throw new IllegalArgumentException("Source and destination accounts must differ.");
        }
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Amount must be greater than zero.");
        }
        if (amount.scale() > 2) {
            throw new IllegalArgumentException("Amount can have at most two decimal places.");
        }
    }

    private static void rollbackQuietly(Connection connection, Exception original) {
        try {
            connection.rollback();
            System.err.println("Transaction rolled back: " + original.getMessage());
        } catch (SQLException rollbackException) {
            original.addSuppressed(rollbackException);
        }
    }
}
